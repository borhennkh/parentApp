# Parent Guide - Professional Parental Control App

A premium, modern Flutter application for parents to monitor and manage their children's mobile experiences. Designed with fintech-level security and trustworthiness.

## 🎨 Design System

### Brand Colors
- **Deep Purple** (#5E548E) - Primary brand color
- **Dark Purple** (#4A4274) - Dark variant
- **Soft Teal** (#2EC4B6) - Accent color
- **Light Purple Tint** (#F3F1FA) - Background
- **White** (#FFFFFF) - Card background
- **Primary Text** (#1E1E2F) - Main text
- **Secondary Text** (#6C757D) - Supporting text
- **Soft Red** (#E63946) - Error states
- **Border** (#E4E6EB) - Borders and dividers

### Design Philosophy
This app embodies:
- **Secure** - Bank-level encryption messaging
- **Premium** - High-quality fintech-style design
- **Trustworthy** - Professional, authoritative interface
- **Calm** - Soft colors and spacious layout
- **Modern** - 2026 design trends
- **Adult-focused** - Zero childish elements

## ✨ Features

### Login Screen Architecture

#### 1️⃣ **Purple Header Section (30% height)**
- Full-width deep purple background
- Shield icon representing security
- App branding: "Parent Guide"
- Dual subtitles:
  - "Protecting your child's digital world."
  - "Monitor activity. Manage access. Stay informed."
- Creates strong security gateway feel

#### 2️⃣ **Floating White Card**
- Clean, elevated card design
- Professional copy: "Sign in to continue"
- Subtitle: "Access your parental dashboard and controls."
- Soft shadows for depth

#### 3️⃣ **Modern Input Fields**
- **Email field** with envelope icon
- **Password field** with lock icon and visibility toggle
- 14px corner radius
- 56px height for comfortable touch targets
- Real-time validation
- Soft purple focus glow
- Red error states with inline messages

#### 4️⃣ **Authentication Options**
- **Primary login button** (full-width, purple, 56px height)
- **Biometric authentication** - Face ID / Fingerprint button (outlined)
- **Remember me** checkbox
- **Forgot password** link (teal accent)

#### 5️⃣ **Social Login**
- Google and Apple login options
- Side-by-side button layout
- Clean outlined style with brand icons

#### 6️⃣ **Trust Indicators**
- 🛡 Bank-level encryption
- 🔒 GDPR compliant
- 👨‍👩‍👧 Trusted by thousands of families
- Builds credibility and trust

### UX Highlights
- **Smooth animations** - Fade-in and slide-up effects
- **Real-time validation** - Email format checking
- **Smart button states** - Disabled until fields valid (70% opacity)
- **Loading states** - Spinner replaces button text
- **8pt grid system** - Consistent spacing
- **Professional typography** - Modern sans-serif hierarchy
- **Accessibility** - High contrast ratios

## 🏗️ Project Structure

```
lib/
├── main.dart                 # App entry point
├── screens/
│   └── login_screen.dart    # Professional login UI with purple header
└── theme/
    ├── app_colors.dart      # Complete color system
    └── app_theme.dart       # Theme configuration
```

## 🚀 Getting Started

### Prerequisites
- Flutter SDK 3.9.2 or higher
- Dart SDK compatible with Flutter version

### Installation

1. **Get dependencies**
   ```bash
   flutter pub get
   ```

2. **Run the app**
   ```bash
   flutter run
   ```

3. **Run tests**
   ```bash
   flutter test
   ```

## 👥 Team Setup (Backend + Keycloak URLs)

Do not hardcode IP addresses in source code.

- The app reads URLs from runtime dart-defines.
- For physical devices, run scripts auto-detect each developer's LAN IP and generate a local file at project root: `.flutter-define.json`.
- This file is ignored by git, so each teammate keeps their own values.

### Standard workflow per teammate

1. Start backend on port `3000` and Keycloak on port `8080`.
2. Make sure services bind to `0.0.0.0` (not only `localhost`).
3. Run the app via script:
   - Windows: `./run.ps1`
   - macOS/Linux: `./run.sh`

### If your team uses a shared backend machine

1. Copy `.flutter-define.example.json` to `.flutter-define.json`.
2. Set both URLs to the shared machine host/IP.
3. Run Flutter with:
   - `flutter run --dart-define-from-file=.flutter-define.json`

### Important network notes

- Phone and backend machine must be on the same network.
- Open firewall ports `3000` and `8080` on the backend machine.
- Android cleartext HTTP is already enabled in this project (`usesCleartextTraffic=true`).

## 📱 Supported Platforms
- iOS
- Android
- Web (responsive design)
- Windows
- macOS
- Linux

## 🎯 Design Specifications

### Typography Hierarchy
- App Name: 24-28px SemiBold
- Card Title: 22px Bold
- Subtitle: 14px Regular
- Labels: 14px Medium
- Input Text: 16px Regular
- Button Text: 16px SemiBold
- Caption: 11-12px Regular

### Spacing System (8pt Grid)
- Micro spacing: 2px, 4px, 6px, 8px
- Small spacing: 12px, 16px
- Medium spacing: 20px, 24px
- Large spacing: 32px, 40px

### Border Radius
- Inputs: 14px
- Buttons: 14-16px
- Cards: 20px
- Icons: 14-16px

### Elevation
- Card shadow: Soft, low blur, subtle depth
- Button shadow: Purple-tinted when active
- Focus glow: Soft purple outline (2px)

## 🌤️ Theme Support
The app includes both light and dark themes:
- **Light mode**: Light purple tint background with deep purple accents
- **Dark mode**: Deep backgrounds (#121212) with maintained contrast

## 🔒 Security & Trust
- Bank-level encryption messaging
- GDPR compliance indicators
- Biometric authentication support
- Remember me functionality
- Secure password handling

## 📄 License
This project is private and not for public distribution.
