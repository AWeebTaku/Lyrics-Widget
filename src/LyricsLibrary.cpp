#include "LyricsLibrary.h"

#include "LyricsController.h"

#include "Keys.h"
#include "LrcParser.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QTimer>
#include <algorithm>
#include <cmath>

LyricsLibrary::LyricsLibrary(QObject *parent) : QObject(parent), m_watcher(this), m_fetcher(this)
{
    m_watcher.setWatchPosition(true); // playheadSec() must follow seeks the player does not announce
    connect(&m_watcher, &PlayerWatcher::trackChanged, this, [this] { if (!m_follow) onTrack(); });
    connect(&m_fetcher, &LyricsFetcher::result, this, [this](quint64 id, const LyricsResult &r, bool final) {
        if (id != m_searchId || !final)
            return;
        m_searchId = 0;
        QString text = !r.synced.isEmpty() ? r.synced : r.plain;
        if (text.isEmpty()) {
            const bool more = !m_skip.isEmpty(); // that was the last one: the next press starts over
            m_skip.clear();
            m_query.clear();
            setStatus(more ? tr("No more results. Press Get lyrics to start over.") : tr("Nothing found for that title and artist."));
            return;
        }
        m_skip << r.sourceId;
        QString note = tr("Result %1 (%2, %3): %4 lyrics.").arg(m_skip.size()).arg(r.provider)
                           .arg(r.srcDur > 0 ? QStringLiteral("%1:%2").arg(int(r.srcDur) / 60).arg(int(r.srcDur) % 60, 2, 10, QLatin1Char('0')) : tr("length unknown"))
                           .arg(!r.synced.isEmpty() ? tr("timed") : tr("untimed"));
        // A remix or edit has the original's lyrics over a different length: spread them over this song's
        const double k = (r.srcDur > 0 && m_track.durationSec > 0) ? m_track.durationSec / r.srcDur : 1;
        if (m_stretchToSong && !r.synced.isEmpty() && k > 0.3 && k < 3.2 && std::abs(k - 1) > 0.03) {
            text = Lrc::mapStamps(text, [k](qint64 ms) { return qint64(ms * k); });
            note += tr(" Stretched by %1% to fit this song's length: use Fit to line them up.").arg(int(k * 100 + 0.5));
        } else {
            note += tr(" Check them, then save, or press Get lyrics for the next result.");
        }
        setStatus(note);
        emit found(text, r.provider);
    });
    QTimer::singleShot(0, this, [this] { m_watcher.start(); });
}

void LyricsLibrary::setStatus(const QString &s, bool busy)
{
    m_status = s;
    m_busy = busy;
    emit statusChanged();
}

void LyricsLibrary::follow(QObject *controller)
{
    auto *c = qobject_cast<LyricsController *>(controller);
    if (c == m_follow)
        return;
    if (m_follow)
        disconnect(m_follow, nullptr, this, nullptr);
    m_follow = c;
    if (c)
        connect(c, &LyricsController::trackInfoChanged, this, &LyricsLibrary::onTrack);
    onTrack();
}

void LyricsLibrary::onTrack()
{
    Track t;
    QString key;
    if (m_follow) {
        if (m_follow->hasPlayer() && !m_follow->songKey().isEmpty()) {
            t = m_follow->currentTrack();
            key = m_follow->songKey();      // the widget's own key: saved lyrics are found again by it
        }
    } else {
        const MprisPlayer *p = m_watcher.active();
        if (p && !p->title().isEmpty()) {
            t.title = p->title();
            t.artist = p->artist();
            t.album = p->album();
            t.id = Keys::trackId(p->url());
            t.durationSec = int(p->lengthUs() / 1'000'000);
        }
        key = t.title.isEmpty() ? QString() : Keys::songKey(t);
    }
    m_track = t;
    if (key == m_key && !key.isEmpty()) {
        emit trackChanged();
        return;
    }
    m_key = key;
    const bool had = m_saved;
    const auto entry = key.isEmpty() ? std::nullopt : m_store.library(key);
    // a cover's original name was saved with the song: the tick comes back with it; else it was the last song's
    {
        const auto sl = m_store.songLang(key);
        if (sl.lang != m_lang || sl.roman != m_romanLang) {
            m_lang = sl.lang;
            m_romanLang = sl.roman;
            emit langChanged();
        }
    }
    m_origTitle = entry ? entry->origTitle : QString();
    m_origArtist = entry ? entry->origArtist : QString();
    // the word times the editor starts from: the providers' (cache), the user's own over them
    QJsonObject w;
    for (const QString &json : {key.isEmpty() ? QString() : m_store.get(key).value_or(StoredLyrics()).words,
                                entry ? entry->words : QString()}) {
        const QJsonObject o = QJsonDocument::fromJson(json.toUtf8()).object();
        for (auto it = o.begin(); it != o.end(); ++it)
            w.insert(it.key(), it.value());
    }
    m_words = w.isEmpty() ? QString() : QString::fromUtf8(QJsonDocument(w).toJson(QJsonDocument::Compact));
    const bool cover = !m_origTitle.isEmpty();
    if (m_cover != cover) {
        m_cover = cover;
        emit coverModeChanged();
    }
    m_saved = entry.has_value();
    m_ignored = entry && entry->source == QLatin1String("none");
    emit trackChanged();
    if (had != m_saved)
        emit savedChanged();
}

void LyricsLibrary::setLanguages(const QString &lyric, const QString &roman)
{
    if (m_key.isEmpty()) {
        setStatus(tr("Play the song first."));
        return;
    }
    m_store.setSongLang(m_key, lyric, roman);
    m_lang = lyric;
    m_romanLang = roman;
    emit langChanged();
    setStatus(tr("Language saved. The widget uses it now."));
}

QString LyricsLibrary::load()
{
    if (m_key.isEmpty())
        return {};
    if (const auto e = m_store.library(m_key))
        return !e->synced.isEmpty() ? e->synced : e->plain;
    if (const auto c = m_store.get(m_key))
        return !c->synced.isEmpty() ? c->synced : c->plain;
    return {};
}

void LyricsLibrary::search(const QString &title, const QString &artist)
{
    Track t = m_track;
    t.title = title.trimmed();
    t.artist = artist.trimmed();
    // An edit names the original ("Alright by Kendrick Lamar, but ..."): look that song up instead
    QString song, by;
    if (Text::splitBy(t.title, song, by)) {
        t.title = song;
        t.artist = by;
    }
    m_stretchToSong = m_cover || Text::editLike(title) || Text::tempoVariant(title) != 0;
    if (m_cover)
        t.durationSec = 0; // the original has its own length: matching must not compare it with this song's
    t.id.clear();  // a search by name, not tied to the playing video
    t.prefer.clear();
    if (t.title.isEmpty()) {
        setStatus(tr("Enter a title first."));
        return;
    }
    const QString query = t.title + QLatin1Char('\n') + t.artist;
    if (query != m_query) { // a new search starts at the best result
        m_query = query;
        m_skip.clear();
    }
    t.skip = m_skip;
    if (m_ignored) { // looking for lyrics by hand takes the song off the ignore list
        m_store.removeLibrary(m_key);
        m_saved = m_ignored = false;
        emit savedChanged();
    }
    setStatus(tr("Searching…"), true);
    m_searchId = m_fetcher.lookup(t);
}

bool LyricsLibrary::save(const QString &text, const QString &title, const QString &artist, const QString &origTitle, const QString &origArtist, const QString &words)
{
    if (m_key.isEmpty()) {
        setStatus(tr("Play the song first: lyrics are saved for the song that is playing."));
        return false;
    }
    if (text.trimmed().isEmpty()) {
        setStatus(tr("There are no lyrics to save."));
        return false;
    }
    LibraryEntry e;
    e.key = m_key;
    e.title = title.trimmed().isEmpty() ? m_track.title : title.trimmed();
    e.artist = artist.trimmed().isEmpty() ? m_track.artist : artist.trimmed();
    e.album = m_track.album;
    e.durationSec = m_track.durationSec;
    e.lang = Text::languageHint(m_track.title);
    e.source = QStringLiteral("edited");
    e.words = m_words = words;
    if (m_cover && !origTitle.trimmed().isEmpty()) {
        e.origTitle = m_origTitle = origTitle.trimmed();
        e.origArtist = m_origArtist = origArtist.trimmed();
    } else {
        m_origTitle = m_origArtist = QString();
    }
    if (Text::usableLrc(text)) {
        e.synced = text;
        for (const LyricLine &l : Lrc::parse(text))
            e.plain += l.text + QLatin1Char('\n');
    } else {
        e.plain = text;
    }
    m_store.putLibrary(e);
    m_saved = true;
    m_ignored = false;
    emit savedChanged();
    setStatus(e.synced.isEmpty() ? tr("Saved as untimed lyrics.") : tr("Saved. The widget uses it now."));
    return true;
}

void LyricsLibrary::ignoreSong()
{
    if (m_key.isEmpty()) {
        setStatus(tr("Play the song first."));
        return;
    }
    LibraryEntry e;
    e.key = m_key;
    e.title = m_track.title;
    e.artist = m_track.artist;
    e.album = m_track.album;
    e.durationSec = m_track.durationSec;
    e.source = QStringLiteral("none"); // no text: the widget shows nothing and does not look the song up
    m_store.putLibrary(e);
    m_saved = m_ignored = true;
    emit savedChanged();
    setStatus(tr("The widget will not look up lyrics for this song. Press Get lyrics to look for them yourself, or save your own."));
}

void LyricsLibrary::remove()
{
    if (m_key.isEmpty())
        return;
    m_store.removeLibrary(m_key);
    m_store.erase(m_key); // also the cached result: it may be the wrong match the user came here to replace, and would be shown again
    m_saved = m_ignored = false;
    emit savedChanged();
    setStatus(tr("Removed from the library. The widget looks the song up again."));
}

QString LyricsLibrary::shiftLines(const QString &text, int firstLine, int lastLine, int shiftMs) const
{
    QStringList lines = text.split(QLatin1Char('\n'));
    for (int i = std::max(0, firstLine); i < lines.size() && (lastLine < 0 || i <= lastLine); ++i)
        lines[i] = Lrc::mapStamps(lines[i], [shiftMs](qint64 ms) { return std::max<qint64>(0, ms + shiftMs); });
    return lines.join(QLatin1Char('\n'));
}

namespace {
const QRegularExpression &leadStamp()
{
    static const QRegularExpression re(QStringLiteral(R"(^\s*\[\d{1,3}:\d{2}(?:[.:]\d{1,3})?\]\s*)"));
    return re;
}
}

double LyricsLibrary::playheadSec() const
{
    if (m_follow)
        return m_follow->hasPlayer() ? m_follow->positionSec() : -1;
    const MprisPlayer *p = m_watcher.active();
    return p ? p->positionUs() / 1e6 : -1;
}

double LyricsLibrary::lineTime(const QString &text, int line) const
{
    const QStringList lines = text.split(QLatin1Char('\n'));
    if (line < 0 || line >= lines.size())
        return -1;
    const auto p = Lrc::parse(lines[line]);
    return p.isEmpty() ? -1 : p.first().timeMs / 1000.0;
}

QString LyricsLibrary::lineText(const QString &text, int line) const
{
    const QStringList lines = text.split(QLatin1Char('\n'));
    return line < 0 || line >= lines.size() ? QString() : QString(lines[line]).remove(leadStamp()).trimmed();
}

// the time to the next timed line, but no more than the line takes to sing (as the widget does it)
int LyricsLibrary::lineDurMs(const QString &text, int line) const
{
    const double start = lineTime(text, line);
    const qint64 sung = Lrc::sungMs(lineText(text, line).size());
    if (start < 0)
        return int(sung);
    const int n = int(text.count(QLatin1Char('\n'))) + 1;
    for (int i = line + 1; i < n; ++i)
        if (const double t = lineTime(text, i); t > start)
            return int(std::min<qint64>(sung, std::lround((t - start) * 1000)));
    return int(sung);
}

QString LyricsLibrary::setLineTime(const QString &text, int line, double sec) const
{
    QStringList lines = text.split(QLatin1Char('\n'));
    if (line < 0 || line >= lines.size())
        return text;
    const QString rest = QString(lines[line]).remove(leadStamp()).trimmed();
    lines[line] = Lrc::stamp(qint64(std::lround(sec * 1000))) + (rest.isEmpty() ? QString() : QLatin1Char(' ') + rest);
    return lines.join(QLatin1Char('\n'));
}

QString LyricsLibrary::retime(const QString &text, double percent, int shiftMs) const
{
    const double k = percent / 100.0;
    return Lrc::mapStamps(text, [k, shiftMs](qint64 ms) { return qint64(ms * k) + shiftMs; });
}

QVariantMap LyricsLibrary::timing(const QString &text) const
{
    const auto lines = Lrc::parse(text);
    if (lines.isEmpty())
        return {{QStringLiteral("lines"), 0}, {QStringLiteral("first"), 0.0}, {QStringLiteral("last"), 0.0}};
    return {{QStringLiteral("lines"), int(lines.size())}, {QStringLiteral("first"), lines.first().timeMs / 1000.0},
            {QStringLiteral("last"), lines.last().timeMs / 1000.0}};
}

QString LyricsLibrary::fit(const QString &text, double firstSec, double lastSec) const
{
    const auto lines = Lrc::parse(text);
    if (lines.size() < 2 || lastSec <= firstSec)
        return text;
    const double a = lines.first().timeMs, b = lines.last().timeMs;
    if (b <= a)
        return text;
    const double na = firstSec * 1000, nb = lastSec * 1000;
    return Lrc::mapStamps(text, [=](qint64 ms) { return qint64(na + (ms - a) * (nb - na) / (b - a)); });
}
