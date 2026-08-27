# SafiTube

<p align="center">
  <strong>A clean, distraction-free way to watch YouTube.</strong>
</p>

<p align="center">
  Follow the channels you care about. Watch the videos you choose.<br>
  No Shorts. No endless recommendations. No algorithmic noise.
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#why-safitube">Why SafiTube?</a> •
  <a href="#architecture">Architecture</a> •
  <a href="#getting-started">Getting Started</a> •
  <a href="#contributing">Contributing</a>
</p>

---

## ✨ Why SafiTube?

YouTube is an incredible platform for discovering and learning from videos.

But the experience can also be distracting.

Endless recommendations, Shorts, trending content, notifications, and algorithmically optimized feeds can turn a simple decision to watch one video into an hour of scrolling.

**SafiTube is an open-source project exploring a different approach.**

Instead of asking:

> *"What does the algorithm want me to watch?"*

SafiTube asks:

> **"What did I choose to watch?"**

The goal is simple:

**Give users more control over their YouTube experience and less unnecessary distraction.**

---

## 🎯 What is SafiTube?

SafiTube is an open-source, Flutter-based YouTube client focused on:

* Intentional viewing
* Channel-based feeds
* Clean video discovery
* Minimal UI
* No Shorts in the main experience
* No endless recommendation feed
* User-controlled subscriptions
* Watch-later organization
* Privacy-conscious architecture

SafiTube is **not intended to be a replacement for YouTube's entire platform**.

It is an alternative interface focused on the parts of YouTube that many people actually want:

**Channels → Videos → Watch**

---

## 🧠 The Philosophy

Traditional video platforms often optimize for:

```text
More recommendations
        ↓
More scrolling
        ↓
More watch time
        ↓
More engagement
```

SafiTube explores a different model:

```text
Choose channels
        ↓
See their videos
        ↓
Choose a video
        ↓
Watch
        ↓
Done
```

The goal isn't to maximize the amount of time you spend in the app.

**The goal is to make the time you choose to spend there more intentional.**

---

## 🚀 Features

### 📺 Channel-focused feed

Follow the channels you actually care about and see their latest videos in a clean chronological feed.

### 🔎 Search

Search for videos and channels without turning the home page into an endless recommendation engine.

### 🚫 No Shorts

Short-form content is intentionally excluded from the primary SafiTube experience.

### 🧹 Minimal distractions

SafiTube aims to remove unnecessary interface elements and recommendation loops.

### 🔖 Watch Later

Save videos for later instead of relying on an algorithm to decide what you should watch next.

### 📚 Collections

Organize videos into your own collections instead of relying entirely on YouTube's recommendation system.

### 🌙 Clean interface

A simple interface designed around watching rather than scrolling.

### 🔓 Open source

The source code is publicly available.

Anyone can inspect it, contribute improvements, report issues, or build their own version.

---

## 🛠️ Tech Stack

SafiTube is built with modern cross-platform technologies.

| Component               | Technology             |
| ----------------------- | ---------------------- |
| Mobile/Desktop UI       | Flutter                |
| Language                | Dart                   |
| Backend                 | TBD / Optional         |
| Database                | TBD                    |
| Search                  | TBD                    |
| YouTube data extraction | `youtube_explode_dart` |
| State management        | TBD                    |

The architecture is intentionally evolving as the project grows.

---

## 🏗️ Architecture

The long-term architecture separates the client, application backend, caching, and YouTube data layer.

```text
                    ┌─────────────────┐
                    │     YouTube     │
                    └────────┬────────┘
                             │
                    Data / Extraction
                             │
                             ▼
                 ┌─────────────────────┐
                 │   Data Layer        │
                 │                     │
                 │ youtube_explode     │
                 └──────────┬──────────┘
                            │
                            ▼
                 ┌─────────────────────┐
                 │    Safi Backend     │
                 │                     │
                 │ API + Cache + DB    │
                 └──────────┬──────────┘
                            │
                            ▼
                 ┌─────────────────────┐
                 │     Flutter App     │
                 └─────────────────────┘
```

A major goal is to avoid making every user request directly dependent on an upstream YouTube request.

Instead:

```text
YouTube
   ↓
Safi data layer
   ↓
Cache / Database
   ↓
Many users
```

This allows the project to scale without treating YouTube as the application's database.

---

## 📦 Project Structure

The project is organized to keep UI, application logic, and data access separated.

```text
lib/
├── core/
│   ├── constants/
│   ├── networking/
│   ├── storage/
│   └── utils/
│
├── features/
│   ├── home/
│   ├── search/
│   ├── channels/
│   ├── videos/
│   ├── playlists/
│   ├── watch_later/
│   └── settings/
│
├── data/
│   ├── models/
│   ├── repositories/
│   └── datasources/
│
└── app/
```

The structure may change as the project evolves.

---

## 🧪 Project Status

> **SafiTube is currently under active development.**

The project is experimental and APIs, architecture, UI, and features may change.

Current development priorities include:

* [ ] Channel discovery
* [ ] Channel video listing
* [ ] Video search
* [ ] Channel following
* [ ] Clean home feed
* [ ] Watch Later
* [ ] Collections
* [ ] Local caching
* [ ] Search indexing
* [ ] Backend architecture
* [ ] Cross-platform support

See the project's [Issues](../../issues) and [Discussions](../../discussions) for current development.

---

## 🏁 Getting Started

### Requirements

Before running SafiTube, make sure you have:

* Flutter SDK
* Dart SDK
* Android Studio or Xcode for mobile development
* Git

Check your Flutter installation:

```bash
flutter doctor
```

### Clone

```bash
git clone https://github.com/ModatherAli/SafiTube.git
cd SafiTube
```

### Install dependencies

```bash
flutter pub get
```

### Run

```bash
flutter run
```

---

## 🤝 Contributing

Contributions are welcome.

There are many ways to help:

* 🐛 Report bugs
* 💡 Suggest features
* 🎨 Improve the UI
* ⚡ Improve performance
* 🧪 Add tests
* 📚 Improve documentation
* 🔧 Improve the architecture
* 🌍 Add translations
* 💻 Submit pull requests

Before making a large change, consider opening an issue or discussion first so the approach can be discussed.

### Development workflow

```text
Fork
  ↓
Create a branch
  ↓
Make your changes
  ↓
Run tests
  ↓
Open a Pull Request
```

---

## 🗺️ Roadmap

### Phase 1 — Foundation

* [ ] Flutter application foundation
* [ ] Video model
* [ ] Channel model
* [ ] Search
* [ ] Channel pages
* [ ] Video lists
* [ ] Basic player integration

### Phase 2 — Personalization

* [ ] Follow channels
* [ ] Personalized channel feed
* [ ] Watch Later
* [ ] Collections
* [ ] Local history

### Phase 3 — Distraction-free experience

* [ ] Shorts filtering
* [ ] Recommendation controls
* [ ] Feed customization
* [ ] Focus mode
* [ ] Minimal notifications

### Phase 4 — Infrastructure

* [ ] Backend API
* [ ] Database
* [ ] Caching
* [ ] Search indexing
* [ ] Background synchronization
* [ ] Improved scalability

### Phase 5 — Community

* [ ] Public contribution guidelines
* [ ] Plugin/extension architecture
* [ ] Community translations
* [ ] Alternative clients and forks

---

## 🔐 Privacy

SafiTube is designed around the principle that users should have control over their viewing experience.

The project aims to minimize unnecessary collection of user data.

Where possible, functionality should work without requiring users to create an account.

The exact privacy model may evolve as backend functionality is introduced.

---

## ⚖️ YouTube & Third-Party Services

SafiTube is an independent open-source project and is **not affiliated with, endorsed by, or sponsored by YouTube or Google**.

YouTube and related trademarks belong to their respective owners.

SafiTube is intended to provide an alternative interface for accessing content that is available through supported YouTube functionality.

Users and contributors are responsible for complying with applicable laws, terms of service, and content rights.

The project does not claim ownership of third-party content.

---

## ⚠️ Disclaimer

SafiTube is provided as an open-source software project for educational and development purposes.

Third-party services can change their interfaces, APIs, or access mechanisms at any time. As a result, functionality involving external services may stop working or require updates.

Please review the applicable terms and policies of any third-party service before deploying or distributing software that interacts with it.

---

## 📄 License

SafiTube is licensed under the **MIT License**.

See [`LICENSE`](LICENSE) for the complete license text.

---

## ⭐ Support the Project

If you find SafiTube useful:

⭐ Star the repository

🐛 Report bugs

💡 Suggest improvements

🤝 Contribute code

📢 Share the project

Open-source projects grow through their communities.

---

## 💬 Philosophy

> **The best recommendation is sometimes no recommendation.**

SafiTube is an experiment in giving people a simpler relationship with online video.

**Choose what you want to watch. Watch it. Move on.**

---

<p align="center">
  <strong>SafiTube</strong>
  <br>
  <em>A cleaner way to watch.</em>
</p>
