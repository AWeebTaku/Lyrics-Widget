// Table-driven checks for the lyric matching in src/Text.h and the LRC helpers. No framework: exit code 1 on failure.
// Build and run:  cmake -B build -S . -G Ninja -DBUILD_TESTS=ON && cmake --build build && ctest --test-dir build --output-on-failure
#include "LrcParser.h"
#include "Text.h"
#include "Palette.h"

#include <cstdio>

static int failures = 0;
#define CHECK(cond) do { if (!(cond)) { ++failures; std::printf("FAIL %s:%d  %s\n", __FILE__, __LINE__, #cond); } } while (0)

static Track track(const QString &title, const QString &artist, const QString &album = {}, int sec = 0)
{
    Track t;
    t.title = title; t.artist = artist; t.album = album; t.durationSec = sec;
    return t;
}
static bool has(const QVector<Candidate> &c, const QString &artist, const QString &title, int within = 99)
{
    for (int i = 0; i < c.size() && i < within; ++i)
        if (c[i].artist == artist && c[i].title == title)
            return true;
    return false;
}
static bool titleOnly(const QVector<Candidate> &c)
{
    for (const Candidate &x : c)
        if (x.artist.isEmpty())
            return true;
    return false;
}

int main()
{
    // where the singing starts: credits and the title banner do not count
    CHECK(Text::firstVocalMs(QStringLiteral("[00:00.00]Loco Papi (Extended Mix) - Sevenn\n[00:12.96]Composed by\uFF1AKevin\n[00:25.92]Go loco loco\n")) == 25920);
    CHECK(Text::firstVocalMs(QStringLiteral("[00:02.06] Go loco loco\n[00:06.12] Go loco loco\n")) == 2060);
    CHECK(Text::firstVocalMs(QStringLiteral("no stamps")) == -1);

    // a TV-size opening: the song is the quote after "OPテーマ：", the show's name is not a song, and the 90 s video
    // may match the full 200 s lyrics (the length is ignored for a cut)
    {
        const Track t = track(QString::fromUtf8("TVアニメ『呪術廻戦』第2期「懐玉・玉折」ノンクレジットOPムービー／OPテーマ：キタニタツヤ「青のすみか」｜毎週木曜夜11時56分～MBS/TBS系列全国28局にて放送中!!"), QString(), QString(), 90);
        const auto c = Text::candidates(t);
        CHECK(has(c, QString::fromUtf8("キタニタツヤ"), QString::fromUtf8("青のすみか"), 2));
        bool allBoxed = !c.isEmpty();
        for (const Candidate &x : c)
            allBoxed &= x.boxed;
        CHECK(allBoxed);
        const Candidate &first = c.first();
        CHECK(Text::score(first, 90, QString::fromUtf8("青のすみか"), QString::fromUtf8("キタニタツヤ"), 200) > 0.5);
        CHECK(Text::shortCut(QStringLiteral("Artist - Song (TV Size)")));
        CHECK(!Text::shortCut(QStringLiteral("Artist - Song (Official Audio)")));
    }

    using namespace Text;

    // ---- which names get searched ----
    {   // a song entry: the player's artist and title, nothing else needed
        const auto c = candidates(track("Heat Waves (Official Video)", "Glass Animals", "Dreamland", 238));
        CHECK(c.size() == 1 && has(c, "Glass Animals", "Heat Waves"));
    }
    {   // "平行線 - Heikousen" by "Eve & suis from Yorushika": the video is named in two scripts, and neither side is the artist
        const auto c = candidates(track("\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A - Heikousen", "Eve & suis from Yorushika", "", 274));
        CHECK(has(c, "Eve & suis from Yorushika", "\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A", 1));
        CHECK(has(c, "Eve", "\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A", 3));
        CHECK(has(c, "Eve & suis from Yorushika", "Heikousen", 4));
        // a title in romaji only: the database's kanji title is the same song when the artist and the length agree
        const Candidate rom{QStringLiteral("Eve"), QStringLiteral("Heikousen")};
        const QString kanji = QString::fromUtf8("\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A");
        const double s = Text::score(rom, 274, kanji, QStringLiteral("Eve"), 279.05);
        CHECK(s >= 0.55 && s < 1.0);
        CHECK(Text::score(rom, 274, kanji, QStringLiteral("Eve"), 240) < 0);                          // another length
        CHECK(Text::score(rom, 274, kanji, QStringLiteral("Someone else"), 274) < 0);                // another artist
        CHECK(Text::score(rom, 274, kanji + QString::fromUtf8("(\xE3\x83\x94\xE3\x82\xA2\xE3\x83\x8E)"), QStringLiteral("Eve"), 276) < 0); // a piano version
    }
    {   // the same video as YouTube names it: "Song - Artist MV" (the artist on the right, with a credit)
        const auto c = candidates(track("\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A - Eve \xC3\x97 suis from \xE3\x83\xA8\xE3\x83\xAB\xE3\x82\xB7\xE3\x82\xAB MV", "Eve & suis from Yorushika", "", 274));
        CHECK(has(c, "Eve \xC3\x97 suis from \xE3\x83\xA8\xE3\x83\xAB\xE3\x82\xB7\xE3\x82\xAB", "\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A", 1)); // first
        CHECK(has(c, "Eve", "\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A", 2));                                                                              // and the first artist alone, second
        CHECK(!has(c, "\xE5\xB9\xB3\xE8\xA1\x8C\xE7\xB7\x9A", "Eve \xC3\x97 suis from \xE3\x83\xA8\xE3\x83\xAB\xE3\x82\xB7\xE3\x82\xAB", 3)); // the song is not the artist
    }
    {   // music videos: the kind of upload is written in many ways, and none of it is part of the song's name
        struct { const char *title, *artist, *wantArtist, *wantSong; } mv[] = {
            {"Kenshi Yonezu \xE7\xB1\xB3\xE6\xB4\xA5\xE7\x8E\x84\xE5\xB8\xAB - Lemon Music Video", "Kenshi Yonezu", "Kenshi Yonezu \xE7\xB1\xB3\xE6\xB4\xA5\xE7\x8E\x84\xE5\xB8\xAB", "Lemon"},
            {"LiSA - \xE7\xB4\x85\xE8\x93\xAE\xE8\x8F\xAF -Music Clip-", "LiSA", "LiSA", "\xE7\xB4\x85\xE8\x93\xAE\xE8\x8F\xAF"},
            {"Ado - \xE6\x96\xB0\xE6\x99\x82\xE4\xBB\xA3 (Official Music Video) / Ado", "Ado", "Ado", "\xE6\x96\xB0\xE6\x99\x82\xE4\xBB\xA3"},
            {"Eve - \xE5\xBB\xBB\xE5\xBB\xBB\xE5\xA5\x87\xE8\xAD\x9A | Kaikai Kitan MV", "Eve", "Eve", "\xE5\xBB\xBB\xE5\xBB\xBB\xE5\xA5\x87\xE8\xAD\x9A"},
            {"Artist - Song OFFICIAL MV", "Artist", "Artist", "Song"},
            {"Artist - Song Official Music Video 4K", "Artist", "Artist", "Song"},
            {"Artist - Song (Official Music Video) - Topic", "Artist", "Artist", "Song"},
            {"Artist - Song (Official Performance Video)", "Artist", "Artist", "Song"},
            {"Hello (Official Music Video)", "Adele", "Adele", "Hello"},
        };
        for (const auto &x : mv)
            CHECK(has(candidates(track(QString::fromUtf8(x.title), QString::fromUtf8(x.artist))), QString::fromUtf8(x.wantArtist), QString::fromUtf8(x.wantSong), 3));
        // a name that ends in a word that can also mean an upload keeps it (a plain "video" is not stripped)
        CHECK(has(candidates(track("Artist - Silent Video", "Artist")), "Artist", "Silent Video", 3));
    }
    {   // an upload by a channel: "Song - Artist" and "Artist - Song" are both tried, early
        const auto c = candidates(track("Come With Me Now - Kongos (High Audio Quality)", "ImMusicFanMusicLover - MusicForLife"));
        CHECK(has(c, "Kongos", "Come With Me Now", 2));
        CHECK(!has(c, "Come", "Kongos", 2)); // "with" is not an artist separator inside a title
    }
    {   // "Song Full Song | Film | Cast | Composer | Singers": the song is the first part
        const auto c = candidates(track("\"Subha Hone Na De Full Song\"| Desi Boyz | Akshay Kumar ,John Abraham | Pritam | Mika Singh, Kumaar",
                                        "Shefali Alvares, Mika Singh, Kumaar and Pritam"));
        CHECK(c.first().title == "Subha Hone Na De");
        CHECK(has(c, "Mika Singh", "Subha Hone Na De"));
    }
    CHECK(cleanTitle("Love Song") == "Love Song"); // only "Full/Video/Lyrical Song" is a label
    {   // "Artist - Song ... VERSION": the dash is the artist's separator, so the "version" at the end must not cut the song off
        CHECK(cleanTitle("Radiohead - Let Down + Choir (Complete) NEW VERSION") == "Radiohead - Let Down + Choir (Complete) NEW VERSION");
        CHECK(cleanTitle("Creep - 2011 Version") == "Creep");           // a short qualifier after the dash still goes
        CHECK(cleanTitle("Hey Jude - Remastered 2015") == "Hey Jude");
        const auto c = candidates(track("Radiohead - Let Down + Choir (Complete) NEW VERSION", "Danny Kuroki"));
        CHECK(has(c, "Radiohead", "Let Down + Choir (Complete) NEW VERSION", 2));
    }
    {   // another artist's song of the same name must not pass for an album track's
        Track t = track("Can't Get You off My Mind", "K E T N E L", "Can't Get You off My Mind", 168);
        CHECK(!titleOnly(candidates(t)));
        t.loose = true; // second pass: the letters joined, and the title alone with a tight length check
        const auto c = candidates(t);
        CHECK(has(c, "KETNEL", "Can't Get You off My Mind"));
        CHECK(titleOnly(c));
    }
    {   // a vocaloid version: every guess carries the singer's name, which a hit must mention
        const auto c = candidates(track("AROUND THE WORLD (MIKU VERSION)", "MIMU"));
        CHECK(!c.isEmpty() && c.first().title == "AROUND THE WORLD");
        for (const Candidate &x : c)
            CHECK(x.hint == "miku");
    }
    {   // "Hatsune Miku" as the artist of her own song is not a "version": no hint
        for (const Candidate &x : candidates(track("Senbonzakura", "Hatsune Miku")))
            CHECK(x.hint.isEmpty());
    }
    {
        Track a, b;
        CHECK(splitTransition(track("guilty as sin x about you || taylor swift & the 1975 (transition)", ""), a, b));
        CHECK(a.title == "guilty as sin" && a.artist == "taylor swift" && b.title == "about you" && b.artist == "the 1975");
        CHECK(!splitTransition(track("Alright - Kendrick Lamar", ""), a, b));
    }

    {   // a remix by the player's own artist: its name inside "(Fletz Remix)" does not make the right side the artist
        const auto c = Text::candidates(track("Kendrick Lamar, SZA - All The Stars (Fletz Remix)", "Fletz", "", 281));
        CHECK(has(c, "Kendrick Lamar, SZA", "All The Stars (Fletz Remix)", 1));
        CHECK(has(c, "Kendrick Lamar, SZA", "All The Stars", 2));   // the original, searched in the first two guesses
        // other videos uploaded by a channel: "Artist - Song (Channel Remix)", "[Nightcore]", "(Sped Up)"
        CHECK(has(Text::candidates(track("Dua Lipa - Levitating (Kygo Remix)", "Kygo", "", 200)), "Dua Lipa", "Levitating (Kygo Remix)", 1));
        CHECK(has(Text::candidates(track("Dua Lipa - Levitating (Kygo Remix)", "Kygo", "", 200)), "Dua Lipa", "Levitating", 2));
        CHECK(has(Text::candidates(track("Billie Eilish - bad guy (Fletz Flip)", "Fletz", "", 200)), "Billie Eilish", "bad guy", 2));
        CHECK(has(Text::candidates(track("The Weeknd - Blinding Lights [Nightcore]", "Nightcore Hub", "", 180)), "The Weeknd", "Blinding Lights [Nightcore]", 1));
        // an artist who really is the right side still is: "Song - Artist"
        CHECK(has(Text::candidates(track("Hitchcock - Yorushika", "Yorushika", "", 214)), "Yorushika", "Hitchcock", 1));
    }
    // ---- how a provider's hit is scored ----
    {
        const Candidate exact{"Glass Animals", "Heat Waves"};
        CHECK(score(exact, 238, "Heat Waves", "Glass Animals", 238) > 1.0);
        CHECK(score(exact, 238, "Heat Waves (Instrumental)", "Glass Animals", 238) < 0);       // no vocals: skipped
        CHECK(score(exact, 238, "Something Else Entirely", "Glass Animals", 238) < 0);
        // same title and artist, a version 20 s longer: still usable, but ranked lower
        CHECK(score(exact, 238, "Heat Waves", "Glass Animals", 258) < score(exact, 238, "Heat Waves", "Glass Animals", 238));
    }
    {   // another artist, same title, 4 s apart: not the same song
        const Candidate c{"K E T N E L", "Can't Get You off My Mind"};
        CHECK(score(c, 168, "Can't Get You off My Mind", "Tones and I", 172) < 0);
        // the same title and length (to the second) is believable across scripts: "ヨルシカ" vs "Yorushika"
        CHECK(score({"Yorushika", "Hitchcock"}, 214, "Hitchcock", "ヨルシカ", 214) > 0.5);
    }
    {   // a cover and another artist's recording of the same title and length: usable, but never confident (the lyrics fetcher
        // takes 0.9 as "enough", and LRCLIB adds 0.15 for a synced answer), so the other providers are asked as well
        const Candidate cover{"Pamela Bates", "Smalltown Boy"};
        const double other = score(cover, 144, "Smalltown Boy", "Marcus Layton, Indiana", 144);
        CHECK(other >= 0.55 && other + 0.15 < 0.9);
        CHECK(score(cover, 144, "Smalltown Boy", "Pamela Bates", 144) + 0.15 >= 0.9);            // the real match is still confident
        CHECK(score({"Yorushika", "Hitchcock"}, 214, "Hitchcock", "ヨルシカ", 214) + 0.15 >= 0.9 - 0.2); // across scripts: not capped
    }
    {   // title alone: the length has to vouch (6 s), or 2 s in the second pass
        Candidate plain{"", "Some Song"};
        CHECK(score(plain, 200, "Some Song", "Anyone", 204) > 0.5);
        CHECK(score(plain, 200, "Some Song", "Anyone", 215) < 0);
        Candidate strict{"", "Some Song"};
        strict.strict = true;
        CHECK(score(strict, 200, "Some Song", "Anyone", 204) < 0);
        CHECK(score(strict, 200, "Some Song", "Anyone", 201) > 0.5);
    }
    {   // a vocaloid version: the hit has to be a vocaloid's too, whatever its length
        Candidate v{"", "Around the World"};
        v.boxed = true;
        v.hint = "miku";
        CHECK(score(v, 231, "Around The World", "Tsukino Mito", 230) < 0);
        CHECK(score(v, 231, "Around The World", "Hatsune Miku", 206) > 0.5); // length is not compared
    }

    // ---- LRC and text helpers ----
    {
        const QString lrc = "[00:01.00] one\n[00:05.50] two\n[00:09.00] three\n[00:12.00] four";
        CHECK(usableLrc(lrc));
        CHECK(!usableLrc("[00:00.00] instrumental"));
        const auto p = Lrc::parse("[00:05.00][00:01.50] chorus\n[00:03.00] verse");
        CHECK(p.size() == 3 && p[0].timeMs == 1500 && p[1].timeMs == 3000 && p[2].timeMs == 5000);
        CHECK(Lrc::stamp(61250) == "[01:01.25]");
        CHECK(Lrc::mapStamps("[00:10.00] a", [](qint64 ms) { return ms + 500; }) == "[00:10.50] a");
        CHECK(incompleteLrc("[00:00.00] a\n[00:01.00] b\n[01:30.00] c")); // a 90 s hole: a verse is missing
    }
    CHECK(tempoVariant("Song (Sped Up)") > 0 && tempoVariant("Song (Slowed + Reverb)") < 0 && tempoVariant("Song") == 0);
    CHECK(langMismatch(QString::fromUtf8("太陽のキスは甘かった 目に受け入れた 夢のように ラジオが知らない曲を流している"), "en"));
    CHECK(!langMismatch("The kisses of the sun were sweet, I didn't blink, I let it in my eyes", "en"));

    // a banner line is not a lyric: "title - artist" even when the player gave no artist (a video), in either order, a few seconds in
    {
        const QStringList titles = {QStringLiteral("Ai \u0110\u01B0a Em V\u1EC1"), QStringLiteral("TIA - Ai \u0110\u01B0a Em V\u1EC1 | Official M/V")};
        const QStringList noArtist = {QString()};
        CHECK(isBanner(QStringLiteral("Ai \u0110\u01B0a Em V\u1EC1 - TIA/L\u00EA Thi\u1EC7n Hi\u1EBFu"), titles, noArtist));
        CHECK(isBanner(QStringLiteral("TIA/L\u00EA Thi\u1EC7n Hi\u1EBFu - Ai \u0110\u01B0a Em V\u1EC1"), titles, noArtist));
        CHECK(isBanner(QStringLiteral("Ai \u0110\u01B0a Em V\u1EC1"), titles, noArtist));
        CHECK(!isBanner(QStringLiteral("Ai \u0110\u01B0a Em V\u1EC1"), titles, noArtist, true));            // not dashed: only at the very start
        CHECK(!isBanner(QStringLiteral("Anh \u0111\u1EE3i em m\u00E3i - nh\u01B0ng em \u0111\u00E3 ra \u0111i r\u1ED3i"), titles, noArtist)); // a lyric with a dash
        CHECK(!isBanner(QStringLiteral("Ai \u0110\u01B0a Em V\u1EC1, anh \u0111\u1EE3i em ngay \u0111\u00E2y"), titles, noArtist));         // a lyric that contains the title
        CHECK(isBanner(QStringLiteral("Loco Papi - Sevenn"), {QStringLiteral("Loco Papi")}, {QStringLiteral("Sevenn")}));
    }

    // the cover colors do not depend on one picture: the shown one first, the other as a fallback, nothing twice
    {
        const QString art = QStringLiteral("file:///tmp/plasma-browser-integration_artwork_X.jpg"), thumb = QStringLiteral("https://i.ytimg.com/vi/ID/hqdefault.jpg");
        CHECK(Palette::sources(art, thumb, false) == QStringList({art, thumb}));
        CHECK(Palette::sources(art, thumb, true) == QStringList({thumb, art}));          // the widget shows the video's own picture
        CHECK(Palette::sources(QString(), thumb, false) == QStringList({thumb}));        // the player gave no cover
        CHECK(Palette::sources(art, QString(), true) == QStringList({art}));             // not a video: the player's cover
        CHECK(Palette::sources(art, art, false) == QStringList({art}) && Palette::sources(QString(), QString(), true).isEmpty());
        // the colors of a picture: a plain red cover gives red, and a cover with no hue gives its greys
        QImage red(32, 32, QImage::Format_RGB32); red.fill(QColor(210, 30, 40));
        const auto pr = Palette::of(red);
        CHECK(!pr.isEmpty() && (pr.first().hue() < 20 || pr.first().hue() > 340));
        QImage grey(32, 32, QImage::Format_RGB32); grey.fill(QColor(128, 128, 128));
        CHECK(!Palette::of(grey).isEmpty());
    }

    std::printf(failures ? "%d check(s) failed\n" : "all checks passed\n", failures);
    // Romanization of other scripts (ICU Any-Latin, plain ASCII out)
    {
        auto r = [](const char *u) { return Romanizer::line(QString::fromUtf8(u)); };
        std::printf("ru: %s\nel: %s\nar: %s\nhe: %s\nth: %s\nhi: %s\nko: %s\nzh: %s\n",
                    qPrintable(r("Я люблю тебя")), qPrintable(r("Σ'αγαπώ")), qPrintable(r("أحبك كثيرا")),
                    qPrintable(r("אני אוהב אותך")), qPrintable(r("ฉันรักเธอ")), qPrintable(r("मैं तुमसे प्यार करता हूँ")),
                    qPrintable(r("사랑해")), qPrintable(r("我爱你")));
        CHECK(r("Я люблю тебя") == QStringLiteral("Ya lyublyu tebya"));
        CHECK(!r("Σ'αγαπώ").isEmpty());
        CHECK(!r("ฉันรักเธอ").isEmpty());
        CHECK(!r("मैं तुमसे प्यार करता हूँ").isEmpty());
        CHECK(r("Hello world").isEmpty()); // Latin needs nothing
        CHECK(r("Café del mar").isEmpty()); // accents alone are not another script
    }
    return failures ? 1 : 0;
}
