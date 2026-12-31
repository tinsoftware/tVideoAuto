# tVideoAuto User Guide

*Tiếng Việt: [huong-dan-su-dung.md](huong-dan-su-dung.md)*

**tVideoAuto** downloads high-quality videos from TikTok, YouTube, Facebook, Instagram, Twitch, Kick, Douyin, Bilibili and
1,000+ other sites; **watches channels** to download new videos automatically, **records livestreams** the moment a channel
goes live, processes videos (vertical 9:16, trim, MP3…) and can **upload to your YouTube** automatically.

Product page: https://tinsoftware.net/app/tvideoauto · Support: tinsoftware89@gmail.com

> ⚠️ **Legal:** only download, record and re-upload content **you own or are allowed to use by its owner**. You are
> responsible for following each platform's terms and copyright law. tVideoAuto does not bypass DRM or paid content and does
> not remove watermarks.

The app's interface language is switched with the **VI / EN** button in the top bar. This guide uses the
English interface names.

## Contents

1. [Install & first start](#1-install--first-start)
2. [Main window](#2-main-window)
3. [Downloading videos](#3-downloading-videos)
4. [Queue](#4-queue)
5. [History](#5-history)
6. [Library – find videos on this computer](#6-library--find-videos-on-this-computer)
7. [Watched channels – auto-download new videos, auto-record lives](#7-watched-channels--auto-download-new-videos-auto-record-lives)
8. [Recording livestreams](#8-recording-livestreams)
9. [Processing rules – folders, file names, YouTube upload](#9-processing-rules--folders-file-names-youtube-upload)
10. [Video tools](#10-video-tools)
11. [Videos that need sign-in (Facebook, Instagram, private…)](#11-videos-that-need-sign-in-facebook-instagram-private)
12. [Sending links from your phone via Telegram](#12-sending-links-from-your-phone-via-telegram)
13. [Clipboard download suggestions](#13-clipboard-download-suggestions)
14. [Uploading to YouTube & other platforms](#14-uploading-to-youtube--other-platforms)
15. [Settings](#15-settings)
16. [Updating the app](#16-updating-the-app)
17. [Data, backup, moving to another computer](#17-data-backup-moving-to-another-computer)
18. [Command line (servers)](#18-command-line-servers)
19. [Troubleshooting](#19-troubleshooting)
20. [FAQ](#20-faq)

---

## 1. Install & first start

**Requirements:** Windows 10 / 11, 64-bit, internet connection.

1. Download `tVideoAuto-win64.zip` from the latest release:
   https://github.com/tinsoftware/tVideoAuto-releases/releases/latest
2. Unzip it to a folder (e.g. `D:\tVideoAuto`) → run **`tVideoAuto.exe`**. No installation needed.
3. Windows SmartScreen may warn because the file is not code-signed: click **More info › Run anyway**.
4. On first start the app downloads the tools it needs into its data folder: **yt-dlp** (downloader), **ffmpeg**
   (merging / processing video and audio), **deno** (needed for YouTube). Wait until the status line says it is done.

**Portable mode (USB stick):** create an empty file named `portable.txt` next to `tVideoAuto.exe` → all data (channels,
settings, history, tools) is kept in the `data\` folder right beside it.

**Language / text size:** the two buttons in the top bar (**VI / EN** and the **Aa** button, from 90 to 175%). Applies
instantly, no restart – downloads, live recordings and uploads keep running, and the current tab and anything you typed stay as they are.

## 2. Main window

| Area | Contents |
|---|---|
| Top bar | Logo (click the logo / app name = **About**), **version button** (always shown, colour = update status – [Updating the app](#16-updating-the-app)), icon buttons (hover to see the name): language **VI / EN**, text size, **Guide** (opens this guide inside the app – works offline: contents, search, *Open in browser (print)* button; **F1** jumps to the section for the current tab), **About** (version, **Check for updates**, shortcuts, contact), **Settings** (far right – opens the Settings tab, **Ctrl+,**) |
| Link row | **PASTE LINK** · link box · **DOWNLOAD** · *Find videos in page source* · *In-app browser* (Windows) · **Rule** box |
| Quick options bar | **Profile** · **Type** · **Quality** · **Format** · **Thumbnail** · **Subtitles** · save-folder button · open save folder · **Download options** |
| Tabs | **Queue** · **History** · **Library** · **Watched channels** · **Rules** · **Video tools** · **Posting schedule** · **Settings** – in workflow order: download → keep → watch → apply rules → process → post |
| Status bar | **Watching: ON / OFF** button · number of channels being watched · free space on the save drive (% bar) · tFolderAudit link |

**Watching: ON / OFF** (bottom left) turns all channel checks (lives and new videos) on or off. Turn it off when you want the
computer quiet – running downloads continue.

## 3. Downloading videos

### Fastest way

Copy a video link (browser, phone apps via chat…) → click **PASTE LINK**. The app pastes and starts downloading right away
with the options currently selected in the quick options bar.

### Pasting one or many links

Paste into the link box (**one link per line**) → click **DOWNLOAD**. The app recognizes the link type:

| Link | What the app does |
|---|---|
| Video / Reels / Shorts | Downloads the video |
| TikTok app Share link (`vt.tiktok.com/…`) | Expands it to the real link, then downloads |
| Live session link (e.g. `tiktok.com/@channel/live`) | **Records the live** (see [section 8](#8-recording-livestreams)) |
| TikTok channel page (`tiktok.com/@channel`) | Live now → records it; not live → tells you and suggests watching the channel |
| **Threads** post (`threads.com/@name/post/…`, Share link `threads.com/share/…`) | Reads the public embed page and downloads the highest quality Threads shows without sign-in (often 720p); image-only / private posts are reported clearly |
| Channel / playlist | Use the **Download entire channel / playlist** button next to it – skips videos already downloaded |

**Download many links** – pasting 2 or more links (or the list button next to **DOWNLOAD**, or dragging a `.txt` / `.csv` file onto the window)
opens a preview box: paste even mixed text (messages, notes – the app picks out the links), **Open .txt / .csv file…**; a table of links
with platform and status *New* · *Already in the Queue* · *Already downloaded (in History)* (skipped by default, tick to download again);
duplicate links (same video, different link form) are merged; a counter *Ready · duplicates · in Queue · downloaded*; pick a **Download profile**
and **Rule** for the whole batch → **DOWNLOAD N VIDEOS**. Videos download in turn per *Settings › Download* (simultaneous downloads, caution level).

The best video and audio are merged into **MP4** automatically. By default **H.264 + AAC** is preferred at the same
resolution so the file plays on every computer, TV and phone (turn this off in *Settings › Download* if you want AV1 / VP9).

### Quick options bar

- **Download profile** – a named set of options; pick one to fill all the boxes next to it:
  *Best available* · *Full HD 1080p – plays on TVs (MP4 H.264)* · *HD 720p* · *480p* · *4K* ·
  *Best picture (AV1 / VP9, MKV)* · *Video + Vietnamese / English subtitles* · *Audio MP3* · *Audio M4A*.
  **Manage profiles…** at the end of the list: add, edit, duplicate, delete, hide / show, reorder, reset to defaults.
  Changing any box turns the profile into *(Custom)*.
- **Type:** Video · Audio MP3 (plays everywhere) · M4A (keeps the original quality) · WAV (uncompressed – for editing).
- **Quality:** Best available · 8K · 4K · 2K · 1080p · 720p · 480p · 360p. Never higher than the source.
- **Format:** Auto (MP4) · MP4 · MKV – only changes the container, no re-encoding, no quality loss.
- **Thumbnail:** saves a `.jpg` with the same name next to the video (MP3 / M4A get the cover and title embedded).
- **Subtitles:** None · Vietnamese · English · both · all (`.srt` with the same name).
- **Save folder:** click to change; the button next to it opens the folder in Explorer.
- **Download options** (last button): all the options above + automatic yt-dlp updates (daily / weekly / off).
- **Rule** (box next to DOWNLOAD): the processing rule used for videos you add by hand – see [section 9](#9-processing-rules--folders-file-names-youtube-upload).

Each job keeps the options it had **when it was added** – changing the bar afterwards does not affect queued jobs.

### No duplicates

Downloaded videos are remembered (`archive.txt`) – pasting the same link again, downloading a whole channel or watching a
channel never downloads the same video twice.

## 4. Queue

Shows every job that is downloading, recording a live, processing or uploading to YouTube.

- **View** (button on the tab): *Cards (thumbnail + progress)* – default · *Compact table* · *Detailed table*; tables can show
  the extra columns **Format · Saved to · Added · Finished**.
- **Sort** (button next to View, or click a column header in table view): *Newest first* (default) · *Oldest first* · *Title A–Z* ·
  *Largest first* · *Status (running → error → done)* · *Most progress first*; the sorted column shows ▲ / ▼ and the choice is remembered.
- **Select several items** (Ctrl / Shift + click, Ctrl+A) → a *N selected* bar appears: **Download now · Stop · Download again · Open folder ·
  Copy link** (one link per line) **· Remove from list · Clear selection** – one click for the whole group.
- **Filter** with the counting chips: *All · Running · Queued · Error · Stopped · Done*.
- **Select several** (Ctrl / Shift + click), then Stop / Download again / Remove them together.
- **Start now:** starts the selected job without waiting for its turn (exceeds the simultaneous-download limit).
- Buttons on each card depend on its state: **Stop · Download again · Open file · Open folder · Log**.
- **Stop while recording a live:** the part already recorded still follows the rule – state *Processing* → *Uploading to YouTube*
  (with %) → *Done* with the **YouTube link** and an **On YouTube** badge; the small **Open on YouTube** button on the card (if the
  file was deleted after upload the main button becomes **YouTube**), also in the right-click menu and the **History** tab. Press **Stop** again while
  processing / uploading to cancel that step.
- **Stop while downloading a normal video:** the unfinished file is dropped and not uploaded; videos already finished (playlist)
  are still processed and uploaded.
- **Right-click menu:** Open file · Open folder · Copy link · Open in browser · Start now (skip the queue) · Download again ·
  Stop · *Split recording – continue in a new file* (lives) · *Resume live watching for this channel* · **Watch this channel** ·
  Stop all · Restart all (stopped / failed) · Log · Remove from list · Clear finished.
- **Errors:** select a failed job → the red strip under the list explains the reason **in plain words with what to do** (private /
  deleted video, age restriction, sign-in required, temporarily rate-limited 429…), with **Download again · Log · Copy error**.
  A live link whose channel is not live → state *Skipped* (not counted as an error).
- Finished videos **move to History** after 30 seconds (can be turned off in *Settings › Download*).

## 5. History

Every video downloaded / recorded / processed: time, platform, channel, size, location.

- **View:** *Cards (thumbnails)* – the default, one card per video with thumbnail, title, channel, size, duration, location and
  action buttons – or *Table* (compact columns).
- **Colour by kind** (colour legend right above the list): ● Downloaded *green* ·
  ● Live recorded *purple* · ● Processed *teal* ·
  ● On YouTube *red* · ● Posted elsewhere *blue* ·
  ● Waiting to post *yellow* (per the [Posting schedule](#posting-schedule) or YouTube quota used up – with the automatic posting time) · ● Error *orange*.
  Cards: a coloured bar on the left + the status text; table: the *Status* column (on Windows the whole row takes that colour).
- **Filter by kind:** the colour legend doubles as filter buttons with a count for each kind – click *Waiting to post* to see only those, click *Error* too to see both;
  click again to drop a kind, click *All* to clear the filter.
- **Group by:** *None · Day* (default – *Today*, *Yesterday*, then each date) *· Channel · Channel group* (the watched channel's
  *Group*) *· Platform · Type* (Video / Livestream / Channel – playlist / Video tools). Each group has a header line with the number
  of videos; click it to select the whole group.
- Toolbar: **Open file** (main button) · **Open folder** · **Upload / publish** · **Highlight clips** · **More actions ▾** (*Open published link ·
  Watch channels · Video tools · Refresh · Clear history*) · **Group by** · **View**. The download options row (Profile · Type · Quality…) only shows on the Queue tab.
- **Open file · Open folder · Open published link** (YouTube or another platform; posted to several places → a list to pick each link + *Copy all links*; also in the right-click menu) · **Refresh** · **Clear history**
  (clears the list only, files stay).
- **Upload / publish:** select one or more videos (file still on disk) → pick a **rule** with destinations (YouTube and / or Vimeo,
  Dailymotion, PeerTube, Telegram – section 14) → each video becomes an *Upload / publish* job in the Queue. Title, description,
  tags, visibility, playlist and account come from the rule. *Delete the local file after a successful upload* is ticked when the
  rule has it on – untick it to keep the files this time. Videos published before can still be picked (the dialog says they will be
  published again). Cards also have a small *Upload / publish* button per video. When done, History records each link
  (*On YouTube, Vimeo…*).
- The **File** column says when the file is gone: *Deleted after uploading to YouTube – old path* (rule option *Delete the local file
  after a successful upload*) or *No longer on this computer – old path* (deleted / moved some other way).
- **Video tools:** sends the selected videos to the *Video tools* tab.
- **Stats** (toolbar button): videos downloaded / posted, a bar per **platform** (YouTube, TikTok, Facebook, Vimeo, Telegram, Storage…),
  average YouTube views after 24 hours / 7 days + the 5 most-viewed videos, per channel, the last 8 weeks; choose 7 / 30 / 90 days / all time.
  **Export CSV…**: one row per video (channel, title, destinations, links, views, YouTube status) – open in Excel / Google Sheets.
  Other platforms don't expose views through their APIs, so only the number of posted videos is counted for them.
- **Suggest title & hashtags (AI)…** (right-click): see [AI title & hashtag suggestions](#ai-title--hashtag-suggestions).
- **Highlight clips…** (right-click): finds the best moments of a long video / live and cuts them into short clips – see [Highlight clips](#highlight-clips).
- **Views 24h** (column in the table view) and the *Views: … (24 hours) · … (7 days)* line on cards: YouTube views after posting –
  see [Views after posting](#views-after-posting).
- **Watch channels:** select one or more videos → adds **their channels** to *Watched channels* (auto-download new videos,
  auto-record lives where the platform has lives). Channels already there are skipped.

## 6. Library – find videos on this computer

The **Library** tab (shortcut **Ctrl+Shift+F**) lists the video files **on this computer** – both videos downloaded with tVideoAuto
and videos from elsewhere – so you can find, sort and reuse them (process, upload) without opening a file manager.

- **Scan folders:** by default the app's save folder, *Videos* (macOS: *Movies*), *Downloads* and *Desktop*. The **Scan folders**
  button → *Add folder…* (external drive, NAS folder…), click a folder name to remove it from the list, *Reset to default*. The app
  never scans whole drives on its own; adding a whole drive asks first (it can take a while).
- **Scanning:** the first time you open the tab the app scans automatically; click **Rescan** when there are new files (click again
  while scanning = *Stop scan*). Scanning runs in the background and **reads only names, sizes and modified dates** – it never opens
  file contents and sends nothing anywhere. Hidden / system folders are skipped.
- **Videos are recognized by file extension:** MP4, MKV, WEBM, MOV, M4V, AVI, FLV, TS, WMV, 3GP, MPG / MPEG, M2TS / MTS, OGV, VOB, F4V.
- **Filters:** the **Search by file name** box (Vietnamese accents optional; **Ctrl+F** while on the tab) · time *Today / Last 7 days /
  Last 30 days / Last year* · size *Under 100 MB / 100 MB – 1 GB / Over 1 GB* · scope buttons **All · Downloaded with tVideoAuto**
  (files in History) **· Save folder · Other folders** with video counts.
- **Sort:** *Recently modified · Name · Size (largest first) · Folder*, and the reverse orders. The **Source** column shows channel ·
  platform for videos downloaded with tVideoAuto.
- **View:** **Cards (thumbnails)** (default) or **Table**. Thumbnails come from History (videos downloaded with tVideoAuto); for other
  videos the app makes one in the background with ffmpeg (frame at 3 seconds, stored in the data folder `library-thumbs`) – cards
  show it when ready.
- **Group by:** *None · Folder · Modified* (*Today*, *Yesterday*, date). Click a group header (card view) to select the
  whole group.
- Toolbar: **Rescan** · **Scan folders** · **Open file** · **Open folder** · **Upload / publish** · **More actions ▾** (*Video tools ·
  Highlight clips… · Rename by template… · Move to folder… · Move to Trash · Export CSV*) · View · Group by · Sort · **Advanced search**.
- **Actions** (toolbar buttons or right-click; select several with Ctrl / Shift): **Open file** (Enter / double-click) · **Open folder** ·
  *Copy path* · **Video tools** (sends the files to the Video tools tab) · **Upload / publish** (using a rule, as in History – for files
  not in History the title is the file name) · *Open source link* (videos downloaded with tVideoAuto) · **Move to Trash** (Delete key;
  restorable from the Trash, never deleted permanently) · **Export CSV** (the list shown – opens in Excel).
- **Rename by template:** select videos → **Rename by template** → type a template with variables (click the buttons to insert):
  `{name}` old name · `{folder}` containing folder name · `{date}` modified date (2026-12-04) · `{time}` modified time (20-15) ·
  `{yyyy}` `{mm}` `{dd}` `{hh}` `{nn}` · `{n}` counter in the displayed order (01, 02…) · `{ext}` extension · `{channel}` `{title}`
  `{platform}` (only for videos downloaded with tVideoAuto) · `{random1}`… (random variables). No extension needed – the old one is
  kept. The **Preview** box shows *old name → new name* before renaming. E.g. `{date} {channel} - {title}`, `Trip {n}`.
- **Move to folder:** select videos → **Move to folder** → pick the destination. On another drive the app copies the file, checks
  the size and only then deletes the old one (the modified date is kept).
- Rename and move both take **companion files with the same name** along (thumbnails `.jpg` / `.webp`, subtitles `.srt` / `.en.vtt`,
  `.info.json`…) and **never overwrite**: a taken name gets *(2)*, *(3)*…; videos downloaded with tVideoAuto get their new path in
  **History** (open file and upload keep working). Runs in the background – the status line shows progress; files open in another
  program are skipped and reported.
- **Advanced search:** the **Advanced search** button opens **tFolderAudit** (same developer) and sends it the folders the Library scans
  (tFolderAudit saves them as a *tVideoAuto* source set and scans; if it is not installed a dialog offers **Download & install** /
  **Choose path…** / **Open download page** – see *Settings › Linked apps*). tFolderAudit: duplicate files by content,
  **real file type detection** by file content (also finds videos whose extension was changed, files without an extension, disguised
  files – *Find files › By type*), folder tree by size, largest files, statistics by file type / age, whole-drive and network-share
  scans with reports.
- Command line: `tVideoAuto-cli --find-videos [<folder>] [--csv <file.csv>]` (see [section 18](#18-command-line-servers)).

## 7. Watched channels – auto-download new videos, auto-record lives

### Adding a channel

**Watched channels › Add channel**:

| Field | Meaning |
|---|---|
| **Link / @channel** | One channel per line – e.g. `https://www.tiktok.com/@name`, `@name`, `https://www.youtube.com/@channel`, `https://www.twitch.tv/channel`. Channels already in the list are skipped. |
| **Platform** | Used for lines with only `@name` (no link) |
| **Display name** | Used for folder / file names; empty = @channel |
| **Group** | e.g. *Sales*, *Partner A* – top-level folder when the rule uses `{group}` |
| **Auto-detect & record livestreams** · *Check live every (seconds)* | Records from the first minute of a live. 60 seconds is reasonable – checking too often may get you temporarily blocked |
| **Auto-download newly posted videos** · *Check new videos every (minutes)* | The first check **only marks existing videos** – it does not download the whole channel |
| **Watch hours** | e.g. `19:00-23:59;05:00-08:00` · across midnight `22:00-02:00` · by weekday `Mon-Fri 19:00-23:00; Sat+Sun` · empty = all day. Channels with hours get **priority** live checks during them; all-day channels are spaced out (Settings › Channel watch & live › Max live checks) – set hours for channels that go live at fixed times so they are never delayed |
| **Download profile / Quality** | For this channel only |
| **Processing rule** | Folders, file names, merging / splitting lives, YouTube upload |
| **Save folder / File name** | Override the rule for this channel (e.g. straight into the main folder) |
| **Note** | Anything you like |

Platforms with **automatic live recording:** TikTok, YouTube, Twitch, Kick, Facebook, Douyin, Bilibili. Instagram and other
sites: new videos only.

Other quick ways to add: *Watch this channel* in the Queue right-click menu, *Watch channels* in History, the `/tlive`
`/tvid` `/tvdls` Telegram commands.

### Managing channels

- **Edit · Duplicate** (adds another channel with the selected channel's settings) · **Delete** · **On / off** (pause, keeps the
  settings – paused channels have a grey background and *OFF*) · **Check now** · **Download entire channel**.
- **Select several channels** (Ctrl / Shift, **Ctrl+A** selects all), then On / off or press **Delete**. The right-click menu has
  **Delete all channels…**.
- **Import CSV / Export CSV:** edit the channel list in Excel – sample file `docs/kenh-mau.csv`.
- *Last successful download* tells you whether a channel is still active.
- **View:** *Cards (thumbnails)* – the default: thumbnail of the latest downloaded video, channel name, labels (group, platform,
  Live, New videos), latest download, status (*Watching · LIVE · Checking · OFF*); a *Check* button (paused channel: *Turn on*)
  and small buttons Edit · Open in browser · On / off · Delete. Or *Table* (columns).

### Global watch schedule

*Settings › Channel watch & live › Channel watch schedule* – e.g. `Mon-Fri 19:00-23:00; Sat+Sun`. Outside the schedule
the app rests and checks no channel. *Schedule new-video downloads* (e.g. `01:00-06:00`) downloads new videos at night.

## 8. Recording livestreams

- **Automatic:** channels with *Auto-detect & record livestreams* are recorded from the first minute. The app waits a random
  **3–9 seconds** before recording (human-like, less likely to be blocked – adjust in *Settings › Channel watch & live*).
- **By hand:** paste a live link (e.g. `tiktok.com/@channel/live`) → recording starts right away.
- **Live drops / connection lost:** the app waits for the live to resume (5 minutes by default) and **merges it into one file**.
- **Split recording – continue in a new file** (right-click while recording): closes the current file (ready to process / upload)
  and keeps recording into a new file without a gap – like OBS.
- **Stop** a watched channel's live recording → that channel's **live recording is on hold** until that live session ends (it
  is not re-recorded right away); use *Resume live watching for this channel* to record again.
- Same channel + same session start time → never recorded twice.
- Lives **always take priority** and never wait behind videos. Lives recorded at once: *Settings › Download*.
- The channel's processing rule decides: discarding very short recordings, how long to wait before merging, **splitting into
  N-minute parts**.

## 9. Processing rules – folders, file names, YouTube upload

**Rules** tab – each rule is a way of saving / processing; assign it to watched channels or pick it in the *Rule* box next to
DOWNLOAD. Editing a rule (or changing a channel's rule) while a livestream is recording / a download is running: joining,
processing, naming and publishing use the **latest settings** – no need to stop recording.

| Section | Contents |
|---|---|
| **Storage & naming** | Rule name · **Subfolder** · **File name** · Convert to MP4 (no re-encoding) |
| **Livestream** | Discard recordings shorter than (seconds) · Merge if the live drops for less than (minutes) · Split into parts of (minutes) |
| **Extra processing after download** | Preset / processing chain (see [section 10](#10-video-tools)) · Keep the original file too |
| **Upload to YouTube** | Automatically upload · Account · Title · Description · Tags · Visibility · Schedule publishing · Playlist ID · Delete the local file after upload |

**Variables in folder / file name / title** (use the insert-variable buttons; the *Example:* line updates as you type):

| Variable | Meaning | Variable | Meaning |
|---|---|---|---|
| `{platform}` | platform | `{date}` | 2026-12-03 |
| `{channel}` | channel name | `{time}` | 19h05 |
| `{group}` | group | `{yyyy}` `{mm}` `{dd}` | year, month, day |
| `{title}` | title | `{hh}` `{nn}` | hour, minute |
| `{id}` | video ID | `{kind}` | video / live |

e.g. folder `{group}/{channel}/{yyyy}-{mm}`, file name `{channel} {date} {time}` → `Sales/Shop A/2026-12/Shop A 2026-12-03 19h05.mp4`.
Use `/` for nested folders.

### Random variables `{random1}`, `{random2}`…

The **Random variables** button on the Rules tab: each variable is **a list of values** (one value per line). Every time a name is
built, the variable is replaced with **one value picked at random** – so file names, titles and descriptions vary when you publish
many videos.

- E.g. `{random1}` = *today · this morning · tonight*, upload title `{channel} live {random1}` → *Shop A live this morning*, next
  time maybe *Shop A live tonight*.
- Works everywhere variables do: the rule's **Subfolder** and **File name**; the **Save folder** and **File name** of a **watched
  channel**; the **Title, Description, Tags** when uploading to YouTube / other platforms. The `{random1}`… buttons sit in the
  *Insert variable* row (hover to see the values).
- Each occurrence picks its own value (folder and file name may differ). Clear all values of a variable to remove it; a variable
  with no values becomes an empty string.
- **The post title is locked in once** when the upload starts: every platform of that post gets **the same title / description /
  tags**; the automatic re-upload (YouTube quota) or *Upload / publish* again for the destinations that failed use exactly that
  locked version (no new random pick). The real title shows on the Queue card (*YouTube: “…”* while uploading, *Posted: “…”* when
  done), notifications (*Uploaded to YouTube: “…” link*), the History card (*Posted: “…”*) and the **Posted title** column in table
  view; right-click › **Copy posted title** copies the title, description and tags. Where a platform limits the length (YouTube
  100 characters, PeerTube 120, Vimeo 128…) the notification shows the shortened version actually sent.
- The free version has **1 variable** (`{random1}`); `{random2}` and beyond are a **PRO** feature (all available during the Pro
  trial). Without Pro, the second and later variables keep their values but are replaced with an empty string. The **Activate Pro…**
  button in the *Random variables* dialog opens the Activate Pro screen ([section 16](#16-updating-the-app)).

## 10. Video tools

**Video tools** tab – cut and process videos already on your computer (or automatically after download, through a rule). It also covers **best-moment / hand-picked cutting**.

**Left – video list:** **Common settings** at the top, then each video tagged **Follows common** or **Own** with a one-line summary.
**Add video** (or drag onto the window, or *History / Library › Cut & process…*, the 🎬 button on a finished live card in the Queue).
New videos **follow the common settings** – set them once for the whole list. For a video that needs something different, select it
and switch to **Own settings** (top right) – or just change something and the app switches that video to Own. *Apply these settings to all videos*
(Source step) makes the selected video's own settings the common ones and puts every other video back on Follows common.

**Right – 4 steps** (click a step name or **Next / Back**; the bottom line sums up *Cut · Format · Save / publish*):

1. **Source** – video info (duration, size, resolution); for Common settings: how many videos follow common / own.
2. **Cut** – *Which part of the video?*
   - **Whole video** – full length kept.
   - **Best moments** – the app finds the liveliest parts (see *Highlight clips* below); Common settings only set **segments × seconds**
     (found while processing), a selected video shows the editor to view / adjust each segment.
   - **Pick segments** (per video only) – set cut points, split evenly, tick the segments to keep.
3. **Format** – *Where will you post it?* **Vertical 9:16** (TikTok, Shorts, Reels) · **Landscape 16:9** · **Square 1:1** · **Keep original**; plus
   **Sharp 1080p**, **Speed up ×1.5**, **Auto subtitles**. **Advanced** = the full step chain (table below): presets 💾 / 🗑, add step, ↑ ↓, chain as text.
   The **Result preview** (Original → Result) sits below.
4. **Export** – **Save to** (empty = next to the original), **Publish by rule** (from Common settings or the Own video);
   **Your results will look like this**: one card per video to be created (frame, frame shape, length, save / publish), click the picture or
   **Play test** = the app really processes the first 6 seconds and opens them. **START CREATING N VIDEOS** → jobs go to the Queue and the videos **leave the list**
   (not queued again next time – results are in History); videos with nothing to do (whole video + original frame) stay. The same file + same chain already waiting / running is not added twice.

### Steps

| Step | Value | Chain example |
|---|---|---|
| Convert to audio | MP3 · M4A · WAV | `audio=mp3` |
| Crop frame | aspect ratio (centred), aspect ratio + keep speaker in frame, or area `widthxheight+x+y` | `crop=9:16` · `crop=9:16@auto` · `crop=640x360+10+20` |
| Resize (scale up / down) | short side or `widthxheight` | `scale=1080` · `scale=1920x1080` |
| Rotate | 90 · 180 · 270 | `rotate=90` |
| Flip | horizontal · vertical · both | `flip=h` · `flip=v` · `flip=hv` |
| Speed up / slow down | 0.25 – 4 (audio pitch kept) | `speed=2` · `speed=0.5` |
| Trim (from – to) | from – to | `trim=0:30-2:15` · `trim=-5:00` |
| Mute | – | `mute` |
| Split into parts | N minutes or N equal parts | `split=10` · `split=3x` |
| Merge files | – (≥ 2 files, runs first) | `join` |
| Encoding quality | fast · normal · high | `quality=high` |
| Auto subtitles | .srt file · burned in · word by word | `subs=srt` · `subs=burn` · `subs=karaoke` |
| Channel branding | logo · intro · name bar · outro (letters `l i n o`) | `brand` · `brand=lo` |
| Highlight clips | clips × seconds | `highlights=3x45` |

Video / audio steps are combined into **a single re-encode** – quality is not lost several times. Trimming / splitting alone
does not re-encode (`-c copy`, very fast; cuts happen at *keyframes* so they may be a few seconds off).

Output is named `<original name> (<summary>)`, e.g. `clip (9x16 1080p).mp4`; split parts → `… - phần 1.mp4`, `… - phần 2.mp4`.

### Result preview

The **Result preview** panel under the file list (drag the splitter to resize) shows exactly what the video will look like
**before processing**:

- **SOURCE** box: the original frame; the **green box is the kept area**, cropped-away parts are hatched red.
- **RESULT** box: the frame after the real steps (crop, resize, rotate, flip), with the output size, which *Part* it belongs to and
  its time in the output video. The box title shows the **output duration** (after trim, speed and splitting), e.g.
  `RESULT · 0:30 · speed ×2`; the SOURCE box shows the source duration.
- **Timeline:** removed parts hatched grey, the kept segment / parts P1…Pn in blue; start – end marks show time and frame
  number (e.g. `▲ 0:30.000 #900`). Drag the **red playhead** to see any frame; **First frame · ← · → · Last frame** buttons,
  ← / → keys step one frame.
- **Detailed notes:** source file info, what each step does (pixels removed on each side, upscale / downscale, duration after a speed
  change), whether it re-encodes, and every part with its times in the source file.

### Processing automatically after download

In a rule (*Extra processing after download*) pick a preset / chain → every video and live of the channels using that rule is
processed automatically before uploading to YouTube. Tick *Keep the original file too* to keep the unprocessed version.

### Auto subtitles

The **Auto subtitles** step (`subs`) listens to the video and writes subtitles – it runs **on this computer** with whisper.cpp (the
video is never sent anywhere; no internet needed once the model is downloaded), after the other steps of the chain.

1. *Settings › Tools › Speech recognition model*: pick the **Model** (*Fast – base* · *Balanced – small*, recommended ·
   *Most accurate – turbo*, slower) and **Spoken language** (*Auto-detect* or a fixed one) → **Get model / install whisper.cpp** (Windows
   also downloads whisper.cpp; macOS: `brew install whisper-cpp`; Linux: install the `whisper-cpp` package or build it and put
   `whisper-cli` on the PATH).
2. Add the *Auto subtitles* step: **.srt** → `<name>.<language>.srt` next to the video (players and YouTube read it);
   **burned in** → text drawn into the picture (good for Reels / TikTok), the .srt file is kept too.

A 10-minute video takes roughly 1–3 minutes with *small* (depends on the computer).

**Word by word (Shorts style)** (`subs=karaoke`): 3–4 words per line, centred near the bottom; the word being spoken turns yellow
exactly when it is said (like popular short-video captions), large Chakra Petch type with a thick outline – readable on a phone even
with the sound off. The `.srt` file is kept too.

### Keep the speaker in frame (vertical 9:16)

In the *Format* step, the **Vertical 9:16** and **Square 1:1** frames have a **Keep the speaker in frame** box (`crop=9:16@auto`). Instead
of always cropping the centre, the app scans the video (4 frames / second, small images) to find where the motion is – the speaker, a hand
holding a product – and **pans the crop smoothly** to follow it (it ignores small movements and jumps right away at scene cuts). It runs
entirely on your computer with ffmpeg; the video is not sent anywhere. Best for landscape videos of one person talking / live-selling streams;
for scenes with several people moving, choose the area yourself with *Crop frame*.

### Channel branding (logo, intro / outro, name bar)

Click the gear button next to **Channel branding** in the *Format* step (or add the `brand` step to a rule's processing chain) to set it up once:

- **Corner logo** – a PNG file (transparent background), one of 4 corners, width as % of the frame; drawn at 85% opacity so it doesn't hide
  the content. For vertical videos use a top corner – TikTok / Shorts buttons often cover the bottom.
- **Intro / outro video** – a short 1–3 second clip; a different aspect ratio or size is fitted to the video automatically.
- **Name bar** – e.g. `@yourchannel`, shown (fading in / out) for the first few seconds at the top (vertical) or bottom (landscape).

Empty parts are skipped. `brand=lo` adds only the logo + outro (`l` logo · `i` intro · `n` name bar · `o` outro).

### Highlight clips

Turns **a live several hours long into a few short clips worth watching** (Shorts, Reels, TikTok) – the app finds **loud / cheering**
moments (compared with this video's normal level, plus how sharply it rises over the previous seconds) and **busy scene changes**,
no internet or AI needed.

- **Cut editor** – *Video tools › Cut* (opened from *History ›* **Cut & process** button, right-click › *Cut & process…*, *Library › right-click › Cut & process…*, the small 🎬 button on a finished live card in the Queue – the video goes to Video tools with the Cut step open):
  **Best moments** and **Pick segments** share one editor:
  - **Highlights (auto)** – the app analyses the video (a live of a few hours takes 1–3 minutes) and suggests clips with a **Score**
    (0–100, against the rest of the video) and **Why** (*loud / cheering*, *N scene changes*). Change **Clips**, **Length (s)** – the list
    updates at once without re-analysing; **Add** = add a clip of your own starting at the current position.
  - **Split (manual)** – like *MP4 Splitter*: set your own **split points** to cut the video into consecutive parts, then tick the parts to keep.
    **Add** (**S** key) = split point at the current position · **Remove part** = merge into the previous part · **Split evenly every … s** · **Clear split points**.
  - **Editor:** a large frame at the current position (in the frame of *Extra processing* – e.g. vertical 9:16); the **timeline** shows a grey
    curve of the video's "activity" (sound + scene changes – spot the good parts by eye), parts in blue, click / drag to seek, **drag the
    edges** of the selected part to adjust the cut; back / forward 5 seconds and 1 frame; **Set start** / **Set end** (**I** / **O** keys) =
    edge of the selected part at the current position. The parts list has **tick boxes** (only ticked parts are exported), **Start · End ·
    Duration**; double-click = play the part.
  - **Play from here** (**Space**) / **Play part** – opens a player window at exactly that point with *ffplay* (Windows: downloaded with
    ffmpeg), *mpv* or *VLC*; with none of them the default app opens the file. ← → keys go back / forward 1 second (Shift: 5 s, Ctrl: 1 frame).
  - Each ticked segment then runs the video's **Format** step (vertical 9:16, 1080p, subtitles…) and becomes `<name> - clip N.mp4`; **Export** › *Publish by rule* = publish each segment when done.
- **Automatically after recording a live** – *Rules › Edit › Extra processing after download*: **Highlights after a live** (number of
  clips, 0 = off), **Clip length**, **Vertical 9:16 clips**. Clips are saved next to the live file and added to History
  (*Processed*); the live file is still posted as usual.
- **During the live** – same place: **Clips during the live, every (minutes)** (0 = off): every N minutes the app takes the part just
  recorded and cuts **its liveliest clip** (length and vertical format as above) into the `live-clips` folder inside the save folder, adding it
  to History; pick **Post live clips with rule** (a rule that posts to Shorts / Reels / TikTok) so clips **go up while the channel is still
  live** – when people look for it most. Recording isn't affected (cut on a separate thread, one clip at a time).
- **Preset** in the Video tools tab: *Vertical highlight clips 9:16 (3 × 45 s)* = `highlights=3x45;crop=9:16;scale=1080`. The `highlights`
  step runs first and the following steps (frame, resolution, subtitles…) apply to each clip; it can't be combined with *Trim* / *Split*.

Scores are based on **sound and picture**, not on what is said – review the clips before posting.

## 11. Videos that need sign-in (Facebook, Instagram, private…)

Private or age-restricted videos, Instagram, Facebook group posts… need you to be signed in. Pick one option in
*Settings › Sign-in & cookies*:

1. **In-app browser** (Windows – recommended): click the browser button next to the link box → sign in to Facebook /
   Instagram… inside the app. Cookies stay on this computer only. The first time, the app installs *Microsoft Edge WebView2* if
   it is missing and restarts.
   On any page, click **Find videos on page** to list every video on it (including videos in comments and stories), then download.
2. **Use cookies from browser** (Chrome, Edge, Firefox…) – close the browser first (an open Chrome may lock the file).
3. **A cookies.txt file** (Netscape format, exported with a browser extension) – takes priority over the two options above. **JSON** files (e.g. Cookie-Editor › Export › JSON) and cookies.txt files missing the *# Netscape HTTP Cookie File* first line are converted automatically; an unreadable file is reported when you save settings and downloads run without cookies (instead of every download failing).

**Find videos in page source** (button next to the link box): a saved page (.html) or pasted page source → lists the videos in
it (Facebook comment videos, stories…). You can also drag an `.html` file onto the window.

## 12. Sending links from your phone via Telegram

Send a link to your own Telegram bot → the computer running tVideoAuto downloads it and reports back.

### Setup (once)

1. In Telegram message **@BotFather** › `/newbot` › choose a name → you get a **bot token**.
2. tVideoAuto: *Settings › Telegram* › tick **Receive links via a Telegram bot** › paste the **Bot token** › **SAVE SETTINGS**.
3. Send your bot `/start <pairing code>` – the 6-digit pairing code is shown under the token box. Your account is added to
   *Allowed accounts*; unknown chats are refused. Remove a number from that box to revoke access.

The app sets the bot's **command menu** itself (type `/` in Telegram to see it) – nothing to set up in @BotFather.

### Commands

| Command | Action |
|---|---|
| *(send a link)* | Download the video at the default quality |
| `mp3 <link>` | Audio only |
| `/tlive <link>` | Watch the channel (auto-record lives) |
| `/tvid <link>` | Watch the channel (auto-download new videos) |
| `/tvdls <link>` | Watch the channel (auto-download new videos, auto-record lives) |
| `/tdlp <link>` | Download the whole channel / playlist |
| `/tjob` | Show videos being downloaded |
| `/thelp` | Help |

### Options

- **Notify when a watched channel goes live** · **Notify when a watched channel's video is downloaded**.
- **Send the file back to Telegram** (up to 50 MB – Telegram's limit).
- **Customize bot…** (advanced): edit the `/thelp` text (with *Restore default*); untick **Set the bot's "/" command menu
  automatically** if you set the commands yourself in @BotFather (`/setcommands`) – the app will not overwrite them.
- The computer only connects out to Telegram, no ports are opened; the bot token is stored encrypted. Where Telegram is blocked:
  fill in **Proxy** under *Settings › Download*.

## 13. Clipboard download suggestions

*Settings › Download* › tick **Clipboard monitoring** (off by default). From then on, copying a link
anywhere → a *New link on the clipboard* card appears in the bottom-right corner of the app window with **DOWNLOAD** (adds it to
the Queue with the current options) and **×** (dismiss). The app never downloads by itself, does not touch the link box and does
not steal focus. **Suggestions shown at once:** 1–5 (default 5, the newest links are kept).
Only **video platform** links are suggested (TikTok, YouTube, Facebook, Instagram, Threads, X, Twitch, Kick, Douyin, Bilibili, Vimeo,
Dailymotion, Reddit, Pinterest, SoundCloud, Bluesky, Telegram…) – ordinary web pages, documents… are ignored. A suggestion **disappears
by itself** once the link is in the Queue / already downloaded (in History), or after **1 hour** – the same video is recognised whatever
the link form (youtu.be ↔ youtube.com/watch, fxtwitter ↔ x.com…). **Share / short links** work too: vt.tiktok.com, tiktok.com/t/…, fb.watch,
facebook.com/share/…, instagram.com/share/…, instagr.am, pin.it, b23.tv…; generic short links (bit.ly, t.co, tinyurl…) are opened (redirects only,
the page is not downloaded) and suggested only when they lead to a video platform.

### Sending links from your browser – tKit tinsoftware extension

The **tKit tinsoftware** extension (Chrome, Edge, Brave, Cốc Cốc, Chromium, Firefox – shared by every tKit app) sends links straight to tVideoAuto:

1. *Settings › Linked apps* › bottom of the page, **Browser – tKit tinsoftware extension** › click **CONNECT BROWSERS**
   (registers every browser on this computer, for the current user only – no admin rights needed). The status line shows which browsers are
   connected; **Disconnect** removes it.
2. Install the tKit tinsoftware extension, then click **Refresh** in the extension.
3. **Right-click a link / video / the current page › Download with tVideoAuto** – the link goes to the **Queue** with the quality & rule selected in
   the quick bar. If tVideoAuto is running (even hidden in the tray, or `--watch`) it picks the link up at once; otherwise the extension opens the app and adds it.
4. The **Download queue** button in the extension: what is downloading, how many %, done / failed (last 20 items); **Open Queue** opens the app on the Queue tab.

Only http(s) links are accepted. The extension does not read your browsing history and opens no network port; tVideoAuto never sends cookies /
passwords / tokens to the extension. Links waiting more than 24 hours without the app running are dropped (no surprise downloads). Command line:
`--browser-status` · `--browser-install [chrome,edge,…]` · `--browser-uninstall [list]` ([section 18](#18-command-line-servers)).

**TikTok videos with a shopping cart (TikTok Shop)** – TikTok doesn't give the video file of these posts to download tools (even with cookies),
only the background music. Open the video in a browser **signed in to TikTok**, let it play, then *right-click › tKit tinsoftware › tVideoAuto ›
Download with tVideoAuto*: the extension reads the video file URL the **page's own player is using** (only on the tab you clicked) and sends it
along; when the download tool only finds the music, the app downloads that file directly (with the browser cookies chosen in *Settings ›
Sign-in & cookies*) and processes it by your rule like any video. Pasting the link in the app has no such step – the app explains why.

## 14. Uploading to YouTube & other platforms

Everyone creates **their own Google key** (free, done once) and can then connect as many channels as they like. Step-by-step
guide inside the app: *Settings › Upload & publish › Guide*.

1. Google Cloud: create a project → enable **YouTube Data API v3** → *Google Auth Platform* (External) → create a client of type
   **Desktop app** → **Download JSON**.
2. tVideoAuto: *Settings › Upload & publish › Guide › Import JSON file* → **Connect account** (once per YouTube channel).
3. Create a rule with *Automatically upload to YouTube* + the account, title (variables allowed), description, tags, visibility
   (Private / Unlisted / Public), Playlist ID → assign the rule to watched channels or pick it when downloading by hand.
4. *Schedule publishing* (optional): **Public after … hours** (e.g. 3) or **Public at …** (this computer's time, e.g. 20:00 – less
   than 15 minutes away moves to the next day). The video goes up as *Private* and YouTube makes it *Public* at that time – meanwhile
   you can still edit the title and thumbnail in YouTube Studio (YouTube does not let apps create *drafts* – Private / scheduled is
   the closest). YouTube only.

**Google's limits:** a project not yet audited by YouTube can only upload **Private** videos (scheduled publishing has no effect either); the upload quota is shared by all
channels of one project.

**Account table & today's quota** (*Settings › Upload & publish*): one row per connected channel – videos uploaded today, last upload,
status (*Ready* / *Channel upload limit reached today* / *Project quota used up*). Select a channel → **Reconnect** (sign-in expired),
**YouTube Studio** (or double-click – review, edit, delete videos on YouTube), **Remove**.
- The quota is per **Google project** (Client ID + Secret) and resets at **midnight Pacific Time**. Google does not let apps read the
  remaining quota, so tVideoAuto **counts by itself**: the line above the table reads *Today: 9 / 100 videos · 91 left · resets at …*.
- **Several computers sharing one key:** turn on *Count across all computers using this Google key* (on by default) – each upload is
  reported to tvideoauto.tinsoftware.net under a **hash** of the key (the key itself is not sent), with the channel and computer name; the
  table shows the total of all computers and *By computer*. Without a connection it counts on this computer.
- *Video uploads / day (Google quota)*: **100** by default – the *Video Uploads per day* row in Google Cloud › YouTube Data API v3 ›
  *Quotas & System Limits* (the **View quota on Google Cloud** button opens that page for your project; its *Current usage* column is
  Google's own count, including uploads made with other tools). Enter the new number if Google grants more. ≤ 10% left / passing
  it → a warning notification on the computer.
- **Real quota from Google Cloud** (recommended): click **Connect Google Cloud** → sign in with the Google account that **manages the
  project** (the owner, or one granted the *Monitoring Viewer* role) – the app only asks to **read monitoring data** (`monitoring.read`)
  and cannot change anything. The project needs **Cloud Monitoring API** enabled (free – **Enable Cloud Monitoring API** opens that
  page). Every 5 minutes the app then reads the same numbers as *Quotas & System Limits*: *Video Uploads per day* (e.g. 9 / 100) and
  *Queries per day* (e.g. 50 / 10,000), including uploads made with other tools; the line above the table reads *From Google (at 15:20):
  9 / 100 videos uploaded today · 91 left · …* and the limit comes from Google (no manual entry). Google records usage a few minutes
  late – right after an upload the app uses the larger of Google's number and its own count. Errors (API not enabled, no permission,
  sign-in expired) show right under the buttons. **Disconnect** = back to counting itself. Command line: `tVideoAuto-cli --yt-quota`.
- When Google **actually** reports the quota is used up (*quotaExceeded* – the whole project; *uploadLimitExceeded* – that channel only),
  every computer using the key **stops trying to upload** until the reset.
- **When the quota runs out the video is kept, never deleted** until it has been uploaded to every destination of the rule (even with
  *Delete after upload* on). The app tells you clearly: a ⏸ tray balloon (shown even when notifications are off), Telegram, the error line
  in the queue / *History* – with the **file path** and the time it will be uploaded again.
- **Automatic retry:** about 10 minutes after the reset the app queues the video again – only the missing destinations (ones already
  published are not repeated). The schedule is stored in *History*, so it survives restarting the app and also works with `--watch`.
  To do it right away, upload again from *History*.

### Posting schedule

Post at a steady pace instead of all at once (channels that post regularly get recommended better): *Rules › Edit › Posting schedule* →
**Post every … hours** (0 = post as soon as done), **From** – **To** (e.g. every 3 hours from 07:00 to 22:00 → 07:00, 10:00, 13:00…).
Each finished video gets the rule's **next free time slot** (at least N hours after the previous one, at the earliest 10 minutes from now).

- **YouTube:** uploaded **right away** as *Private* with a scheduled publish time – YouTube makes it public at the slot, **even if this
  computer is off**.
- **Other platforms** (Vimeo, Telegram, Facebook…): the app **posts when the slot arrives** – the app (in the tray) or
  `tVideoAuto-cli --watch` must be running; if the computer was off at that time, it posts as soon as it's back. The file is kept until
  it is posted everywhere.
- **Posting schedule tab** (after Video tools; the number on the tab = videos still waiting to post, e.g. *Posting schedule (3)*): every video with a slot – **Post time**, **Status** (*Waiting for post time* · *Waiting ·
  YouTube scheduled* · *YouTube publishes at …* · *Published*), locked title, destinations, rule, file. **Post now** = post the waiting
  destinations right away (the publish time on YouTube stays – change it in YouTube Studio); **Unschedule** = waiting destinations
  won't be posted automatically any more (the file is kept; post again from History).
- **Week view** (the default; the **List** / **Week view** button switches): a 7-day grid (today → 6 days ahead) × hours, each video a small
  card in its posting slot – **blue** = destinations still waiting, **purple** = YouTube has the publish time, **gray** = published; the red line
  = now. Cell backgrounds are tinted green by **Best time to post** (darker = hours when the channel's videos get watched most). **Drag a
  card to another cell** to change its posting time (the minutes are kept): waiting destinations are rescheduled; for a video YouTube
  already holds, the app changes its publish time on YouTube too (50 quota units). The new time must be at least 15 minutes from now.
  Clicking a card selects that video for *Post now* / *Unschedule* / *Open file*; hover to see the title and destinations.

**Best time to post** (below the list on the Posting schedule tab): an **hour × weekday** map colored by the **first-24-hour views** of
the YouTube videos posted from the app – each video is compared with **its own channel's** usual level (big and small channels count
equally); darker = more views, a small dot = a video was posted at that time. The top line shows the 3 best hours; the box on the right
shows **one channel**; hover a cell for the numbers (e.g. *Saturday 20:00 – 1.4× usual · 3 videos posted*). Needs **≥ 20 videos** with
24-hour views (turn on *Track post-upload views*) – until then the map is grey with *Not enough data yet*.

*Rules › Edit › Posting schedule* › **Pick times from data (best time to post)**: within *From – To*, the app posts at the channel's
**highest-scoring hours** (still ≥ N hours apart, as many slots per day as the even grid) instead of 07:00, 10:00, 13:00…; without
enough data the even grid is used as before.

### Subtitles on YouTube & auto chapters `{chapters}`

- *Rules › Edit › Upload to YouTube* › **Upload subtitles to YouTube**: if the video has a `.srt` file with the same name (from the
  *Auto subtitles* step or downloaded with it), the app adds it to the YouTube video after posting (language taken from the file name).
  Costs **400 quota units** per video (an upload costs 1,600). YouTube accounts connected with an older version must **Reconnect** once
  to grant the extra caption permission.
- **Add English subtitles (bilingual)** (next to the box above): whisper.cpp **translates the speech into English** on this computer → the
  app uploads an extra *English* subtitle track to YouTube (file `<name>.en.srt` next to the video, 400 quota units) – viewers abroad can
  follow and YouTube search finds it in English. Skipped when the video is already in English. The *Most accurate* model (turbo) can't
  translate – pick *Fast* / *Balanced* in *Settings › Tools*.
- **`{chapters}` variable** in the *Description*: the app builds a **chapter list** from the subtitles – splitting at the longest pause around
  each mark (about one chapter every 2–3 minutes, 3–15 chapters), each titled with the first sentence of its part:

  ```
  00:00 Hi everyone, today I'm reviewing
  02:31 Design and feel in the hand
  05:12 Real-world battery life
  ```

  Put `{chapters}` **at the end of the description** (after your intro and links). YouTube only shows chapters when the first one is at
  **00:00**, there are **at least 3**, each **at least 10 seconds** long – otherwise the variable stays empty (it never breaks the
  description). Shorts have no chapters. If the video has no subtitles yet, the app runs speech recognition first (needs the model in
  *Settings › Tools*). Edit chapter titles in YouTube Studio if you want them shorter.

### Auto thumbnail

*Rules › Edit › Upload to YouTube* › **Auto thumbnail**: after posting, the app picks the **best frame** of the video – 16 evenly spread
points (skipping the very start / end), plus the 4 most **lively moments** for videos of 1 minute or more (loud audio, scene changes – as in
*Highlight clips*); black, washed-out, single-color or blurry frames are dropped, the rest are scored on sharpness, contrast and
brightness – then exports a **1280×720** image and sets it as the thumbnail. Vertical / square videos are centered on a blurred copy of
themselves (no stretching, no black bars).

- **Thumbnail text** (optional): e.g. `{title}` (the posted title) or fixed text; every variable of the posted title works – `{channel}`, `{date}`, `{random1}`… (random variables get the same value as that post's title / description), e.g. `*{random1}* {date}`. Write `*text*` to give that phrase the **accent color**
  (an accent phrase starts a new line); the font size shrinks to fit (≤ 3 lines), text is never cut. Empty = no text.
  **Line breaks with `>`**: `Daily>Recipes>Part 1` → 3 lines *Daily* / *Recipes* / *Part 1* exactly as written (up to 5 lines; the app only shrinks the font,
  it doesn't re-wrap); a line with `*…*` gets the accent color.
  **Emoji** (🐸 🔥 ❤️ ✅ 🇻🇳…) are drawn **in color** in place – Noto emoji images (Google) are downloaded once when needed and reused; with no internet at render time the emoji are left out (no empty boxes).
- **Layout preview**: right below the thumbnail fields an illustrative preview shows how the image will look – change the theme, layout, shape, text or corner badge and it updates instantly (the real thumbnail uses the video's best frame).
- **Thumbnail theme** – color set: *Default* · *Live selling* · *Food* · *Gaming / entertainment* · *Vlog / travel* · *News* · *Random* – each video gets a different color set, so thumbnails don't all look alike.
- **Thumbnail layout**: *Auto* (with text → Big text + frame) · *Full frame, text below* · *Big text + frame* (text column on a color panel,
  frame on the right – vertical: text on top, frame below) · *Full frame, text on color* · *Color border, text on top*.
- **Thumbnail shape**: *Auto (by video)* – **short vertical / square** videos (≤ 3 min – Shorts, Reels, TikTok) → **vertical 1080×1920**, long / landscape
  videos → **landscape 1280×720**; or force Landscape 16:9 · Vertical 9:16 · Square 1:1.
- **Thumbnail corner label**: e.g. `LIVE`, `NEW`, `PART 2` – top right, on the accent color.
- Everything runs **on your computer with ffmpeg** – no AI, the video is not sent anywhere; bold Chakra Petch font.
- Uses **50 quota units** per video. YouTube only allows custom thumbnails on **phone-verified** channels (youtube.com/verify) – if not
  verified the video is still posted and the app shows ⚠ *Auto thumbnail failed*.

**Choose a thumbnail** – *History* or *Library › right-click › Thumbnail…*: right below the text / theme / shape / label fields a **quick preview of the 4 layouts** uses a frame from the video itself – type or change the theme and it updates instantly; click **Create options** and the app builds **8 options** (the 3 best frames × layouts)
from the text / theme / shape / label you enter → click one → **SAVE THUMBNAIL** = file `<video name>.thumb.jpg` next to the video (it follows
renames / moves). When posting to YouTube the app uses this chosen picture instead of the auto thumbnail (even if the rule's Auto
thumbnail is off); *Remove chosen thumbnail* goes back to automatic.

**View / save thumbnails in History** – the posted thumbnail (auto or chosen) and an image just chosen in *Thumbnail…* are **kept** in the data folder
(`history-covers` – still there after the video is deleted); the History card shows that thumbnail and gets a small image button (or *right-click ›
Posted thumbnail…*) → a large preview: **SAVE IMAGE…** (copies it wherever you like, named after the posted title) · *Open image* (your image viewer).

**YouTube Studio's Test & compare** – YouTube tries up to 3 thumbnails on viewers and keeps the one with the best watch time (more accurate
than any guess; only possible inside Studio – the YouTube API doesn't offer it): in the *Thumbnail…* dialog **Ctrl + click** to mark 3 images
(green border) → **Save 3 for Test & Compare** → the app saves `A.jpg`, `B.jpg`, `C.jpg` into a `<video name> - Test & Compare` folder next to the
video and opens it; then YouTube Studio › video › Thumbnail › *Test & compare* → pick the 3 images (you can swap one for a Studio AI suggestion).
Without marks the app takes the selected image + 2 with a different frame / layout. The video gets a marker (`<video name>.abtest`) so
*Swap the thumbnail when a video underperforms* doesn't interfere with YouTube's test.

**Thumbnails on other platforms** – the same picture (the chosen one, otherwise auto-made when *Auto thumbnail* is on) is sent when posting:

| Destination | Thumbnail |
|---|---|
| Vimeo · PeerTube · Facebook Page (regular video) | the picture itself |
| Telegram | a small copy (long side 320 px – Telegram only takes small thumbnails) |
| TikTok (direct post) · Instagram Reels | these don't take a picture – the app sets the video's **best frame** as the cover (a timestamp) |
| Dailymotion · Facebook Reels · TikTok Inbox (draft) | not set yet – the platform picks |

A thumbnail error never fails the post: the video still goes up and the app shows ⚠ *Auto thumbnail failed*.

**Swap the thumbnail when a video underperforms** – *Settings › Upload & publish › Swap the thumbnail when a video underperforms after 24 hours*
(needs *Track post-upload views*): a YouTube video with **24-hour views below 60% of the channel's usual** (median, needs ≥ 5 measured videos)
gets a **different thumbnail** (another good frame, theme / layout, text = the first few words of the title) replaced on YouTube (50 quota
units), with a notification. **7 days** later the app compares its day 2–7 view growth with the channel's other videos and reports whether
the new thumbnail *did better* or *no better*. Each video is swapped once; the video file must still be on this computer (not with *Delete
the local file after a successful upload*).

Command line: `tVideoAuto-cli --thumb <video> [--text "text *accent*"] [--theme 0-6] [--layout 0-3] [--shape auto|16x9|9x16|1x1] [--badge LIVE] [--out image.jpg]` (`--theme 6` = random);
add `--variants 8` = 8 options into the `--out` folder.

### Duplicate content check

Before posting, the app compares the **video fingerprint** (16 evenly spread frames) with the videos **already posted to the same channel /
account** – it also recognises trimmed, resized or re-encoded copies. A duplicate → **not posted there**, the file is kept, and ⚠
*Duplicate of “…” posted at …* is shown. Turn it on / off in *Rules › Edit* (**Don't post videos that duplicate content already posted to
the same channel**, on by default); to post once anyway: *History › Upload / publish* › tick **Post even if duplicate content**. For a channel that replays a pre-recorded video (every live recording is a duplicate), also tick
**Duplicate live recordings: move to Trash** – a live recording that is a duplicate everywhere it would be posted goes to the Trash (restorable) to save disk space.
Destinations that only copy files (Drive, FTP…) are not checked. This is **your own** check against posting the same video twice by
mistake – not a way around a platform's copyright system.

### Pre-upload check & loudness

*Rules › Edit* › **Pre-upload check** (on by default): before sending, the app checks the video against **each destination's rules** – a
destination that would surely reject it is **skipped** with ⚠ the reason (the file is kept; fix it and post again from History) instead of
uploading hundreds of MB only to be refused:

| Destination | Checked rules |
|---|---|
| YouTube | ≤ 12 hours, ≤ 256 GB · a note when > 15 minutes (channels without a verified phone number are refused) |
| TikTok | 3 seconds – 10 minutes, ≤ 4 GB, video H.264 / H.265 / VP8 / VP9 |
| Instagram Reels | 3 seconds – 15 minutes, ≤ 1 GB, video H.264 / H.265, audio AAC |
| Facebook Reels · regular video | Reels 3–90 seconds, ≤ 1 GB · video ≤ 4 hours, ≤ 10 GB |
| Telegram | ≤ 50 MB per file |
| Dailymotion | standard: ≤ 2 hours, ≤ 4 GB · Premium Creators & Edge: ≤ 64 GB |

It also **notes** (still posts): a landscape video going to a vertical 9:16 destination (TikTok, Reels – add a *Vertical 9:16* step), a video without audio.

**Normalize loudness before posting (-14 LUFS)** (off by default): the app measures the video's **loudness** (EBU R128); more than 1.5 LU
away from -14 LUFS (the level YouTube, TikTok and Spotify use – too quiet makes viewers turn up the volume, too loud gets turned down by the
platform) → it posts an **adjusted copy** (picture untouched, only the AAC audio is redone) – the original on disk is unchanged, the
temporary copy is deleted after posting.

Command line: `tVideoAuto-cli --preflight <video> [--loudness]` – prints the result per destination (✅ / ⚠ / ❌) and the loudness; exit
code 1 when a destination would refuse it.

### Hot folder

*Settings › Upload & publish › Hot folder*: pick a folder + a **rule** → every video **dropped into that folder** gets the rule's *Extra
processing after download*, then is **posted to the rule's destinations** – great with your **phone's Google Drive / OneDrive / iCloud sync
folder**: shoot, the video syncs to the computer and posts itself. The app checks every 30 seconds (the app in the tray or `--watch` must be
running); only video files directly in the folder (not subfolders), once **fully copied** (size stable); each file is picked up **once**
(remembered in `hotfolder-done.txt`), the original stays as is. Leave the folder box empty = off.

### Views after posting

Turn on in *Settings › Upload & publish › Track after posting* (on by default): **24 hours** and **7 days** after a YouTube video goes
public, the app asks YouTube for its view count (1 quota unit for up to 50 videos) → the *Views 24h* column and the *Views* line in History,
and `get_history` for AI assistants. A missed mark (computer off for over 2 days / 10 days) is skipped.
The **Random variables** dialog uses these numbers: each value shows *average views (videos)*; poor values (from 3 videos, average below
half of the variable's overall level) get a **Remove poor values** box – tick it to stop picking that value.

**Status tracking** (same box, now called *Track after posting: views (24 hours, 7 days) + video status*): for 14 days after posting, the app
alerts you right away (⚠ event + notification) when YouTube **rejects** a video (copyright, duplicate, terms of use…), **fails to process** it
(unsupported codec, damaged file), takes over 3 hours to process, the video is **removed / switched to Private**, or **blocked in some countries**
(country codes listed). Each status is reported once; the History card shows the matching error line. Videos no longer on YouTube stop being tracked.

### AI title & hashtag suggestions

Optional, using **your own Anthropic API key** (pay per use – each suggestion costs very little):

1. Create a key at console.anthropic.com › *API Keys* and paste it into *Settings › Upload & publish › Title & hashtag suggestions (AI) ›
   Anthropic API key* (stored encrypted on this computer, sent only to api.anthropic.com). Choose the **Model**: Opus 5.6 (best writing, default) ·
   Sonnet 5.6 (cheaper) · Haiku 5.5 (cheapest).
2. History › right-click a video › **Suggest title & hashtags (AI)…** – the app sends the **original title, channel name and subtitles** (if made
   with *Auto subtitles*; for long videos only the beginning) – **never the video file**.
3. The result dialog: 5 titles (pick one and edit freely), a description and hashtags → **USE FOR POSTING**: it becomes that video's fixed post
   content – the next *Upload / publish* uses exactly this instead of the rule's templates.

AI can be wrong – always review before posting. Command line: `--ai-suggest <file>`.

### Publish to other platforms (Vimeo, Dailymotion, PeerTube, Telegram, Facebook, Drive…)

*Settings › Upload & publish › Add account* → pick the platform → fill in → **CONNECT** (the app checks right away). The table below lists
the added accounts: select a row → **Edit** (or double-click – passwords / one-time codes must be entered again; rules using it keep working) or **Remove**:

| Platform | What you need |
|---|---|
| **Vimeo** | developer.vimeo.com › *Create an app* › *Generate an access token*: choose *Authenticated (you)*, tick the **Upload** + **Edit** scopes → paste the token. Free plans have storage limits; *Unlisted* may need a paid plan. |
| **Dailymotion** (experimental) | Dailymotion Studio › *Organization settings › API keys* › create a **Private API key** with all *Manage videos* permissions → paste key + secret, channel ID, pick a category and the **account plan**. Dailymotion is moving to a new API – report failures to tinsoftware. |
| **PeerTube** | Server address (e.g. `https://peertube.example.org`) + username + password – the password is used once and not stored. |
| **Telegram channel / group** | Add the bot (from *Settings › Telegram* or your own) to the channel as an **admin allowed to post** → enter `@channelname` or the `-100…` ID. Telegram bots can only send files **up to 50 MB**. |
| **Facebook Page** | Your own Meta app – see [Facebook Page](#facebook-page-videos--reels) below. |
| **Instagram Reels** | An Instagram Business / Creator account linked to a Facebook Page + your own Meta app – see [Instagram Reels](#instagram-reels) below. |
| **TikTok** | Your own TikTok for Developers app – see [TikTok](#tiktok) below. |
| **Google Drive · OneDrive · Dropbox** | Save folder → **CONNECT** → the browser opens the sign-in page → **Allow** → back to the app. See [Saving to cloud drives](#saving-to-google-drive-onedrive-dropbox-ftp--sftp-rclone). |
| **FTP · SFTP** | Server (`host:port`), username, password, save folder – e.g. a NAS at home. |

**Dailymotion upload limits** (per rolling 24 hours): *Users & Standard Creators* ≤ **15 videos**, ≤ **10 hours** in total; *Premium Creators & Edge* ≤ **96 videos**. The app counts your uploads – once the limit is reached it **doesn't send** (it would be rejected) and re-posts exactly when there is room again; the Queue card shows an orange **Waiting to re-post** · *Re-posting at …* (not counted as Failed), the video stays on disk. Uploads / limit for each account are shown in Settings › Upload & publish (info column). Posting many videos a day: set the rule's **Posting schedule** (e.g. every 2 hours) to spread them out.

Then *Rules › Edit › Publish to other platforms* → tick the accounts. They share the title, description, tags and visibility with
YouTube (YouTube doesn't need to be on). With *Delete the local file after upload*, the file is deleted only after publishing
succeeded **everywhere**. If one destination fails → *Retry* in the Queue publishes only where it failed, no duplicates. Secrets are
stored encrypted on this computer.

### Facebook Page (videos & Reels)

Facebook doesn't let outside apps publish without review, so each user uses **their own Meta app** in Development mode – no
review is needed when you are both the app admin and the Page admin:

1. **developers.facebook.com** › *My Apps* › **Create App** → pick the Page management use case (*Manage everything on your
   Page*) → name the app → create. Keep the app in **Development** mode.
2. *App settings › Basic*: copy the **App ID** and **App Secret**.
3. **Graph API Explorer** (developers.facebook.com/tools/explorer) › pick your app › *User or Page* = **Get User Access Token** →
   tick **pages_show_list**, **pages_read_engagement**, **pages_manage_posts** → *Generate Access Token* → sign in, allow the
   Page → copy the token.
4. tVideoAuto: *Settings › Upload & publish › Add account › Facebook Page* → paste the **App ID**, **App Secret**, **access
   token**; in *Page* enter the Page name or ID (leave empty if you manage only one Page) → **CONNECT**.

The app exchanges the short-lived token (1–2 hours) for a long-lived one and gets a **Page token that doesn't expire**; only the
Page token is stored (encrypted on this computer), **the App Secret is not stored**. Changing your Facebook password or removing
the app's permission invalidates it – connect again.

- **Publish as:** *Automatic* (vertical 9:16 videos of 3–90 seconds → **Reels**, everything else → **Video**) · *Video* · *Reels*.
  Facebook allows **30 Reels** published through the API per 24 hours.
- *Private / Unlisted* in the rule → the video is uploaded to the Page but **not published** (draft) – publish it later in Meta
  Business Suite. *Public* → published right away.
- Title and description come from the rule; Reels use title + description as the caption.

### Instagram Reels

Instagram only allows API posting for **Business** or **Creator** accounts **linked to a Facebook Page** (Instagram › *Settings ›
Account type*; link the Page in Meta Business Suite). It uses the same **Meta app** as Facebook Page above:

1. Meta app (Development mode) – add the **Instagram** product (*Instagram API with Facebook Login*).
2. **Graph API Explorer** › *Get User Access Token* with **instagram_basic**, **instagram_content_publish**,
   **pages_show_list**, **pages_read_engagement** → copy the token.
3. tVideoAuto: *Settings › Upload & publish › Add account › Instagram Reels* → paste the **App ID**, **App Secret**, **access token**;
   in *Instagram account* enter the `@username` (leave empty if only 1 account is linked to your Pages) → **CONNECT**.

- Posted as **Reels** (also shown on the profile grid), videos of **3 seconds – 15 minutes**; caption = title + description + tags as
  `#hashtags` (up to 30). Instagram picks the cover from the video.
- Instagram has **no Private / draft mode** for API posts – the rule must be **Public**, otherwise the app reports an error and doesn't post.
- Instagram's limit: **50 API-published posts per 24 hours** per account.

### TikTok

TikTok allows posting through the **Content Posting API** of **your own** TikTok for Developers app:

1. **developers.tiktok.com** › *Manage apps* › **Connect an app** → add the **Login Kit** and **Content Posting API** products
   (turn on *Upload* – and *Direct Post* if you want to post directly).
2. *Login Kit › Redirect URI* (Desktop): add `http://localhost:47890/tiktok/` (the add-account dialog shows this address).
3. tVideoAuto: *Settings › Upload & publish › Add account › TikTok* → paste the **Client key**, **Client secret**, choose the
   **Posting mode** → **CONNECT** → the browser opens the TikTok sign-in page → **Authorize** → return to the app.

- **TikTok inbox (draft)** (default, no TikTok app review needed): the video goes to the account's inbox – open the TikTok app on your
  phone, add music / effects if you like, then **Post**. History records the TikTok Studio link.
- **Direct post**: posted right away, caption = title + description + tags as `#hashtags`. If the app **isn't approved by TikTok** (audit)
  the video is **Only me**; once approved and the rule is *Public*, it's public to everyone.
- The sign-in key (refresh token) is stored **encrypted on this computer** and refreshed on every post; if you remove the app's access on
  TikTok, connect again.
- If port `47890` is used by another app, the app tells you – close that app and try again.

### Saving to Google Drive, OneDrive, Dropbox, FTP / SFTP (rclone)

Copies downloaded videos to a cloud drive / NAS using **rclone** (open source); the app downloads it into the `tools` folder when
you add the first account.

- **Google Drive / OneDrive / Dropbox:** enter a *Save folder* (e.g. `tVideoAuto/2026`, created automatically) → **CONNECT** → the
  browser opens the sign-in page → **Allow** → back to the app (the waiting window has a *Cancel* button). Google Drive only grants
  access **to files the app creates** (`drive.file`) – the app can't read your other files. OneDrive uses the account's default drive.
- **FTP / SFTP:** server (`192.168.1.10:21`), username, password, save folder – the password is obscured the rclone way and stored
  encrypted.
- **Create a share link** (Drive / OneDrive / Dropbox): on → after copying, the app creates an *anyone with the link can view* link
  and saves it to History. Off → History shows where the file was saved (e.g. `Google Drive: tVideoAuto/2026/clip.mp4`), visible
  only to you.
- rclone's sign-in keys are stored **encrypted in the account** (not in a shared `rclone.conf`); rclone refreshes them when they expire.
- Proxy: rclone uses the system proxy (`HTTPS_PROXY` variable).

## 15. Settings

The left column picks a settings group; each group has its own page (long pages scroll inside). Remember to click **SAVE SETTINGS** (top left of the Settings tab) after making changes – it saves every page at once.

| Page | Main options |
|---|---|
| **General** | Language, text size · **Start with the computer** (hidden in the tray) · Closing the window = minimize to the system tray · Start minimized · Notify when a channel goes live, has a new video, or a video is uploaded to YouTube |
| **Download** | Save folder · **Keep at least free (MB)** – below this, no new job starts and running jobs stop safely (default 2048, 0 = off) · **Auto disk cleanup** (see below) · Download options · Move finished videos to the History tab · Videos downloaded at once · **Caution with platforms**: *Off* (no spacing) · *Balanced* (default: 2 s spacing, max 2 downloads / platform, 10 live checks / minute, waits 3–9 s before recording a live) · *Careful* (5 s, 1 download / platform, 6 checks / minute, waits 5–15 s – when often rate-limited) · *Custom* (set the fields yourself) · Max simultaneous downloads per platform · Delay between requests to the same platform · **Auto-retry on temporary errors** (default 3 times, waiting 1 → 2 → 4… minutes; never when blocked by the platform, private / deleted videos or sign-in required – the error card shows *auto-retry at …*; failed / stopped / skipped jobs older than 7 days leave the Queue on their own – they stay in History, and a watched channel's failed video is not added again) · Prefer H.264 + AAC · Speed limit · Proxy · Clipboard download suggestions ([section 13](#13-clipboard-download-suggestions)) |
| **Channel watch & live** | Start channel watching when the app opens · Channel watch schedule · Schedule new-video downloads · **Max live checks (per minute per platform)** (default 10 – channels with their own hours get priority during those hours; all-day channels share the rest, their interval stretches automatically at random times; when the platform rate-limits it stretches more and only shrinks after 30 quiet minutes; 0 = no limit) · Livestreams recorded at once · Random wait before recording a live · **TikTok live stream**: *Sharpest* (default) / *Prefer H.264* |
| **Sign-in & cookies** | See [section 11](#11-videos-that-need-sign-in-facebook-instagram-private) |
| **Upload & publish** | Track after posting · Hot folder · Title & hashtag suggestions (AI) · YouTube, Vimeo / Dailymotion / PeerTube / Telegram / Facebook Page / Instagram Reels / TikTok, Google Drive / OneDrive / Dropbox / FTP / SFTP – see [section 14](#14-uploading-to-youtube--other-platforms) |
| **Telegram** | Sending links from your phone – see [section 12](#12-sending-links-from-your-phone-via-telegram) |
| **AI assistant (MCP)** | PRO – let Claude, VS Code Copilot, Cursor… control tVideoAuto: allow connections · allow actions · allow uploads / posts · config snippets (Copy buttons) · remote MCP – see [section 18](#18-command-line-servers), *AI assistants* |
| **Linked apps** | tinsoftware desktop apps (tFolderAudit, tNetKit, tCleanKit) find each other on this computer (each app registers itself when opened – no admin rights needed): status (version, path) · **Open** · **Install / reinstall…** (latest version from the official release page, SHA-256 checked – Linux: install the package from the download page) · **Choose path…** (app stored elsewhere) · **Move…** (only when the app is installed – copies it to a new folder, checks every file, deletes the old one, fixes shortcuts) · **About**. Download & install: choose a folder – the app installs **straight into it** (a folder with other files asks to use a subfolder) · bottom of the page: **Browser – tKit tinsoftware extension** – **CONNECT BROWSERS** / **Disconnect** ([section 13](#13-clipboard-download-suggestions), *Sending links from your browser*) |
| **Tools** | yt-dlp, ffmpeg: **Install / reinstall** · **Speech recognition model** (auto subtitles – model, spoken language, **Get model / install whisper.cpp**) · **Update yt-dlp** |
| **License & updates** | **Pro license**: status (trial / Pro) · **Activate Pro…** · **Buy a license** – [Activate Pro](#activate-pro) · **tVideoAuto updates**: Check for updates on startup · **Check for updates** · **Clean up old versions** (old update files & temp files) · **Support › Save diagnostics file…**: a .zip to send to support when something goes wrong (version, disk space, tools, settings, recent errors & logs – no tokens, passwords or cookies; your user name → `<user>`; asks whether to include links & titles of failed videos) · **Install folder**: path · **Open folder** · **Move…** (copies the whole install folder to a new place, reopens the app there and deletes the old folder; fixes shortcuts, start with the computer, AI assistants – running jobs stop) |

### Auto disk cleanup

*Settings › Download › Auto disk cleanup* (or click the **Storage** bar in the status bar) – cleans up **fully posted videos** so the
disk doesn't fill up:

- **Fully posted videos:** *Off* · **Move to Trash** (can be restored – but space isn't freed until the Trash is emptied) ·
  **Delete permanently** · **Move to archive storage** (copies to a Google Drive / OneDrive / Dropbox / FTP / SFTP account added in
  *Upload & publish*, then deletes the local file once the copy is done).
- **When posted more than … days ago** (default 30; 0 = not by age) and / or **when free space drops below … GB** – the **oldest**
  posted videos go first until there's enough space (only videos posted at least 1 day ago).
- **Only** videos with a post link (YouTube or another platform) **inside the save folder** are touched. **Never cleaned up:** videos not
  posted yet, still waiting to post (quota, failed post) or with an upcoming Posting schedule slot, files in other folders (Library,
  `--upload`). Companion files with the same name (thumbnail, subtitles…) go with the video.
- **Preview & clean up now**: lists the videos that would be cleaned up (name, size, date) → confirm. The app also runs it **2 minutes
  after it opens** and then **every 6 hours** (also `--watch`); results show as notifications, log: `cleanup-log.csv` in the data folder.
- **Clean other junk…**: opens **tCleanKit** (Clean up tab) to clean temp files, browser caches, Windows Update, Zalo, AI & developer
  caches – preview, quarantine, undo. No tCleanKit yet → the app offers to download & install it from the official release page.
- Command line: `tVideoAuto-cli --cleanup --dry-run` (list only) · `tVideoAuto-cli --cleanup` (clean up per Settings).

**Being polite to platforms:** the app limits parallel downloads per platform, spaces out requests and starts jobs a few seconds
apart; when a platform says requests are too frequent (HTTP 429 / captcha) the app **backs off** 1 → 2 → 4… minutes (up to 30)
and retries. Keep the defaults to avoid being blocked.

## 16. Updating the app

- **Version button** (first of the right-hand top bar buttons, always shown): **green** = up to date (click → About, with the check time) ·
  **orange** = *X available* / *Restart to update* (click → update box) · **red** = *… · outdated* (the new version came out ≥ 30 days ago or you are ≥ 2 versions behind) ·
  **dark** = not checked yet (click to check). In a narrow window it shrinks to icon + version.
- The app checks for a new version on startup (at most once a day). When one is available the version button turns orange
  **… available**; click it and the app downloads it, verifies it (SHA-256), replaces its files and **restarts**.
  Or click **About** (ⓘ) › **Check for updates**, or *Settings › License & updates › Check for updates*.
- The **new version** box shows **What's new** – the list of changes in that version (also on the release page) – then choose **Update now**
  (or **Open download page** when this computer can't update itself) or **Later**; tick **Skip this version** to stop reminders for it.
- Running downloads stop during the update – update when the app is idle.
- **Clean up old versions** deletes old versions and temp files from previous updates (the app also cleans up on start).
- **yt-dlp** (the downloader) should be updated often – platforms change frequently. The app updates it automatically as set in
  *Download options*; when a platform suddenly fails: *Settings › Tools › Update yt-dlp*.

### Activate Pro

- On first run the app starts a **30-day Pro trial**; when it ends, **PRO** features are locked and the free part (downloads, live
  recording, watched channels, rules, video tools, Library, uploads…) keeps working. Current PRO features: 2 or more random variables · AI assistant (MCP).
- Open *Settings › License & updates* › **Activate Pro…** (or **About** (ⓘ) › **Activate Pro**) – the screen shows the status (*Pro trial: N days left* / *Pro – user name*), the **machine
  ID** (*Copy machine ID* button) and a key box:
  - **Short key** `TVA-XXXX-XXXX-XXXX-XXXX` → **Activate** (online, the server counts the computers using the key).
  - **Long key** `TVA1-…` or a **`.lic` file** (*Open .lic file…* / *Paste*) → **offline** activation.
  - No Internet on this computer: **Copy activation page link** (with the machine ID) → open it on a phone / another computer, enter
    the short key → get a long key bound to this computer and paste it into the box.
- **tKit Suite key** (*tKit Suite*, `TKS-…` / `TKS1-…`): **one key unlocks Pro in every tKit app** (tFolderAudit, tNetKit, tVideoAuto,
  tCleanKit and future apps), sold **yearly**, seats counted **per computer** (several apps on one computer still use 1 seat). Enter it in
  the Activate Pro box of any tKit app – it is stored in a shared place on the computer (`%APPDATA%\tinsoftware\tkit.lic` · Linux / macOS
  `~/.config/tinsoftware/tkit.lic`) and the other tKit apps pick it up. The status reads *Pro – tKit Suite · …*; *Settings › License & updates*
  shows *Applies to: …*. Upgrading from a single-app `TVA-…` key: the shop deducts its remaining value. Removing a Suite key removes it from every tKit app on the computer.
- **Remove key from this computer** before moving the key to another computer. **Buy / renew Pro** opens the tVideoAuto page on
  tinsoftware.net.

## 17. Data, backup, moving to another computer

- Data folder: `%APPDATA%\tVideoAuto\` (portable mode: `data\` next to `tVideoAuto.exe`).
- Contains `channels.json` (channels), `rules.json` (rules), `settings.json` (settings), `presets.json` (processing presets),
  `archive.txt` (downloaded videos – duplicate protection), `history.jsonl` (history; above 8 MB, records older than a year whose file is gone move to `history-archive-<year>.jsonl`), `tools\` (yt-dlp, ffmpeg), `youtube\`
  (YouTube sign-in, encrypted).
- **Backup / move:** copy the whole data folder (except `tools\` – the app downloads it again). The YouTube sign-in and the Telegram
  bot token are encrypted for your Windows account – on another computer connect / paste them again. The channel list can also
  be moved with **Export CSV / Import CSV**.
- Videos are saved to `Videos\tVideoAuto` by default. Files being downloaded live in `.tva-work\`; if the app is closed abruptly
  they are moved to `_Chưa xử lý` (unprocessed) on the next start.

## 18. Command line (servers)

`tVideoAuto-cli` shares its data with the desktop app – handy for servers and Task Scheduler.

```
tVideoAuto-cli --download <URL> [--quality best|4320|2160|1440|1080|720|480|360|audio] [--rule <name>] [--out <folder>]
tVideoAuto-cli --download <URL> --profile tv1080      # use a download profile
tVideoAuto-cli --all <channel / playlist URL>
tVideoAuto-cli --check-live @channel                  # exit code 0 = live now
tVideoAuto-cli --watch                                # watch channels & record lives until Ctrl+C (Telegram runs too)
tVideoAuto-cli --channels | --add-channel <URL|@channel> [--name ..] [--group ..] [--new] [--no-live]
tVideoAuto-cli --yt-quota                             # today's YouTube quota (Google Cloud connected: Google's real numbers)
tVideoAuto-cli --upload <file> --rule <name> [--title ".."] [--allow-dup]   # post an existing file with a rule (follows its Posting schedule)
tVideoAuto-cli --yt-views                             # measure due 24-hour / 7-day views + video status + how each random-variable value performs
tVideoAuto-cli --stats [--days 30] [--csv stats.csv]  # cross-platform stats (0 = all time); --csv one row per video
tVideoAuto-cli --ai-suggest <file> [--title ".."] [--target "YouTube Shorts"]   # suggest 5 titles, a description, hashtags (Anthropic API key in Settings)
tVideoAuto-cli --highlights <file> [--count 3] [--sec 45]   # suggest highlights (to cut: --process "highlights=3x45;crop=9:16")
tVideoAuto-cli --preflight <file> [--loudness]                # pre-upload check: each destination's rules (+ LUFS loudness); exit 1 = refused somewhere
tVideoAuto-cli --thumb <file> [--text "text"] [--theme 0-6] [--layout 0-3] [--shape auto|16x9|9x16|1x1] [--badge LIVE] [--variants 8] [--out …]   # Thumbnail: best frame, several layouts
tVideoAuto-cli --cleanup [--dry-run]                  # Auto disk cleanup per Settings (--dry-run: list only)
tVideoAuto-cli --diag [file.zip] [--no-links]         # Diagnostics file for support (no tokens, cookies or passwords)
tVideoAuto-cli --import channels.csv | --export channels.csv
tVideoAuto-cli --process "<chain | preset name>" <file> [file…] [--out <folder>] [--dry-run]
tVideoAuto-cli --find-videos [<folder>] [--csv <file.csv>]   # Library: list videos on this computer (default: scan folders)
tVideoAuto-cli --capabilities                          # JSON: version & options accepted when another tinsoftware app calls (tKit Link)
tVideoAuto-cli --find-app tfa|tnk|tva                  # find a tinsoftware app on this computer (exit 0 found · 1 missing · 2 bad name)
tVideoAuto-cli --browser-status                        # tKit tinsoftware browser extension: which browsers are connected
tVideoAuto-cli --browser-install [chrome,edge,brave,chromium,firefox,cốc cốc]   # connect (default: every browser on this computer)
tVideoAuto-cli --browser-uninstall [list]              # disconnect
tVideoAuto --page queue|history|library|channels|rules|process|schedule|settings   # open the window on that tab (already running → show it)
tVideoAuto-cli --profiles | --presets | --startup on|off|status | --install-tools | --version | --help
```

`--dry-run` only prints the preview (size, kept segment, parts) without processing.

### AI assistants – MCP server (PRO)

Let AI assistants (Claude Desktop / Claude Code, VS Code Copilot agent mode, Cursor…) call tVideoAuto through **MCP (Model Context Protocol)** –
the same way as tNetKit and tFolderAudit: *"download these links in 1080p with the Shorts rule"*, *"which channel is live?"*, *"which jobs failed and why?"*.
The assistant starts the program itself – nobody types commands.

**On this computer (stdio) – the quickest way:** *Settings › AI assistant (MCP)* › **Add to every AI assistant on this computer** – tVideoAuto
writes the right config file for Claude Desktop (including the Microsoft Store version), Claude Code, Cursor, Windsurf, Antigravity, Gemini CLI,
VS Code (Copilot), Cline, Codex (OpenAI), LM Studio – only the assistants installed on this computer. Before changing a file it always makes a
**backup** `<file>.bak-tva-<time>`, keeps every other entry, and fixes files broken by a pasted second `{ }` block (Claude reports *Unexpected
non-whitespace character after JSON*) or `mcpServers` pasted into `"preferences"` by mistake. One row per assistant: *not found on this
computer* · *installed, not added yet* · **added** · *config broken – click Add / fix*, with **Add / fix** · **Remove** buttons. Then **quit** the
assistant completely (Claude Desktop: right-click the tray icon › Quit) and reopen it.

Edit by hand (config with the right path on the same page, **Copy** buttons) or use the command line:

```
tVideoAuto-cli --mcp-clients                       # list AI assistants on this computer + status
tVideoAuto-cli --mcp-install all                   # or a name: claude-desktop, claude-code, cursor, vscode, codex…
tVideoAuto-cli --mcp-uninstall cursor
tVideoAuto-cli --mcp-config
claude mcp add --scope user tvideoauto -- "C:\Tools\tVideoAuto\tVideoAuto-cli.exe" --mcp     # Claude Code, then: claude mcp list
```

Claude Desktop: *Settings › Developer › Edit Config* → paste into `claude_desktop_config.json`:
`{ "mcpServers": { "tvideoauto": { "command": "…\\tVideoAuto-cli.exe", "args": ["--mcp"] } } }`.
Read-only tools run inside `--mcp`; downloads / processing run in the app – if it is not open it starts in the tray (headless: `--watch`).

**Remote (assistants on the web / phone)** – *Settings › AI assistant (MCP)* › tick **Receive commands remotely via tvideoauto.tinsoftware.net** › Save ›
**Copy connection link**, then add it to the assistant as an HTTP MCP server (link like `https://tvideoauto.tinsoftware.net/mcp/tva_…`, or
`https://tvideoauto.tinsoftware.net/mcp` with `Authorization: Bearer tva_…`). This computer only calls out (no open ports); the server only relays and stores nothing.
The link is a key – if it leaks, click **New token**. Headless: turn on `mcpRemote`, then `tVideoAuto-cli --mcp-remote-url` prints the link.

| Tool | What it does |
|---|---|
| `get_status` · `list_queue` · `get_job` | app status, queue, one job's details (progress, files, error) – **read-only** |
| `get_history` · `list_channels` · `find_videos` · `list_options` | History, watched channels, Library (videos on this computer), profiles / rules / processing presets – **read-only** |
| `download` · `process_video` · `retry_job` | add links to the queue, process local videos (new files), retry failed jobs |
| `stop_job` · `watch_channel` | stop a job, watch a channel – **always two steps** |
| `upload_video` | upload / post with a rule – only with *Let AI assistants upload / post videos*, **always two steps** |

- **Two steps:** the first call returns a **plan and a confirmation code** and the assistant must ask you; only after you agree does it call again with
  the code. Untick *Let AI assistants act* = read-only. Prompts included: `download_videos`, `channel_report`, `queue_check`.
- Every call is logged in `mcp-log.csv` (data folder, **Open MCP log** button). Results (video titles, channels, paths) **are sent to that AI provider**.
  Cookies, passwords and sign-in tokens are never returned.
- PRO feature: when not activated / trial ended, tools reply with how to activate. Test with `npx @modelcontextprotocol/inspector tVideoAuto-cli --mcp`.

## 19. Troubleshooting

| Problem | What to do |
|---|---|
| One platform suddenly fails for every video | *Settings › Tools › Update yt-dlp* |
| *Sign-in required* / private / age-restricted / Instagram fails | Use the *In-app browser* or cookies – [section 11](#11-videos-that-need-sign-in-facebook-instagram-private) |
| *tVideoAuto could not save its data* (previously: *Stream write error*) | The drive holding the data folder (see About › Data stored in) is full or another program locks the file. Previous data is kept; free up space and the app saves again |
| *Temporarily rate-limited (429)* / captcha | The app backs off and retries. Lower simultaneous downloads, check channels less often (live ≥ 60 seconds) |
| YouTube asks to *confirm you're not a bot* | Use cookies (sign in), update yt-dlp, check less often |
| A channel shows *LIVE · storage almost full – not recording* | Free space on the storage drive is below *Keep at least free* (Settings › Download): the app doesn't record live so recordings don't break halfway. Free up space, turn on *Auto disk cleanup* or use **Clean other junk…** (tCleanKit) |
| A channel is live but the app does not record | Check: **Watching: ON**, the channel is not turned off, you are inside its *watch hours* / the *watch schedule*, the channel is not *on hold* (you stopped this session) |
| TikTok live shows *Age-restricted live (18+)* | The creator limited the live to adults – TikTok only gives the stream to **signed-in** (adult) accounts. Sign in to TikTok and pick a cookie source in *Settings › Sign-in & cookies*: on Windows use the **in-app browser** or **Firefox** (recent Chrome / Edge lock their cookies from other tools), or a cookies.txt file. The app retries on the same card |
| TikTok live shows *no stream could be fetched yet* | TikTok says the channel is live but gives no stream link (common in some regions). For channels that only stream H.265 the app picks the H.265 stream – this needs a recent ffmpeg (*Settings › Tools › Install / reinstall*; Linux: the latest ffmpeg). The app keeps **one card** per channel and retries on that card, waiting 5 → 10 → 20 → 30 minutes; a new live session is tried at once |
| A live channel is recorded several times and later copies say *Duplicate of …* | The channel replays a pre-recorded video; each break / restart is a new recording. The app does not post duplicates again; to save disk space tick *Duplicate live recordings: move to Trash* in the rule |
| No new jobs start, drive full warning | Free up disk space or lower *Keep at least free* |
| A live recording is split into several files | The live dropped for longer than the rule's *Merge if the live drops for less than* – increase the minutes |
| Video has no picture on a TV / phone | Use the *Full HD 1080p – plays on TVs (MP4 H.264)* profile |
| Telegram bot does not reply | *Settings › Telegram › Status*; check the token, that the app is running, network / proxy |
| `/thelp` or the command menu is outdated | Update the app; restart it so the bot reconnects |
| SmartScreen blocks the app | **More info › Run anyway** (the file is not code-signed) |

Reporting a problem: select the failed job › **Copy error** (or **Log**) → email it. Never send cookies or your bot token.

## 20. FAQ

**Is the app free?** Yes. yt-dlp, ffmpeg and deno are open-source and downloaded separately to your computer.

**Can it download DRM videos (Netflix…), paid courses, or remove watermarks?** No – the app does not and will not support that.

**Does it keep recording when I close the window?** Yes, if *Closing the window = minimize to the system tray* is on. To quit
completely: right-click the tray icon › *Quit* (if a live is being recorded the app asks first – what was recorded is kept).

**What if the computer is off / asleep?** The app cannot record when it is not running. For 24/7 recording: turn on *Start with
the computer*, disable Windows sleep, or run `tVideoAuto-cli --watch` on a server.

**Download a video again?** Duplicates are blocked by `archive.txt`. To download again: right-click › *Download again*.

**Is my data sent anywhere?** No. The app only connects to the video platforms, Google (when uploading to YouTube), Telegram
(when the bot is on) and GitHub (update checks). Cookies, the bot token and the YouTube sign-in stay on your computer.
