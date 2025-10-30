# Firebase SMS Authentication Setup Guide

This guide will help you configure Firebase Authentication with SMS verification for your StoryShare app.

## 1. Create a Firebase Project

1. Go to the [Firebase Console](https://console.firebase.google.com/)
2. Click "Create a project" or "Add project"
3. Enter your project name (e.g., "storyshare-app")
4. Choose whether to enable Google Analytics (recommended)
5. Wait for the project to be created

## 2. Enable Authentication

1. In your Firebase project, click on "Authentication" in the left sidebar
2. Go to the "Sign-in method" tab
3. Click on "Phone" in the sign-in providers list
4. Toggle the "Enable" switch to turn it on
5. Click "Save"

## 3. Configure Phone Authentication

### For Testing (Development)
1. In the Phone sign-in method settings, scroll down to "Phone numbers for testing"
2. Click "Add phone number"
3. Add test phone numbers with their corresponding verification codes:
   - Phone: `+15555551234`
   - Code: `123456`
4. Click "Save"

### For Production
1. You'll need to configure your app's SHA keys (Android) and bundle ID (iOS)
2. Follow the platform-specific setup below

## 4. Add Firebase to Your Flutter App

### Option 1: Using FlutterFire CLI (Recommended)
1. Install the FlutterFire CLI:
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   ```

2. Login to Firebase:
   ```bash
   firebase login
   ```

3. Configure your Flutter app:
   ```bash
   cd /path/to/your/storyshare-audiorecorder
   flutterfire configure
   ```

4. Select your Firebase project and platforms (iOS, Android, macOS, Web)
5. This will automatically generate the `lib/firebase_options.dart` file

### Option 2: Manual Configuration
If you prefer to configure manually, replace the placeholder values in `lib/firebase_options.dart` with your actual Firebase project configuration.

## 5. Platform-Specific Setup

### iOS Setup
1. In Firebase Console, go to Project Settings > General
2. Click "Add app" and select iOS
3. Enter your iOS bundle ID (from `ios/Runner/Info.plist`)
4. Download the `GoogleService-Info.plist` file
5. Add it to your `ios/Runner` directory in Xcode
6. In Xcode, make sure the file is added to the Runner target

### Android Setup
1. In Firebase Console, go to Project Settings > General
2. Click "Add app" and select Android
3. Enter your Android package name (from `android/app/build.gradle`)
4. Download the `google-services.json` file
5. Place it in the `android/app/` directory

### Enable multidex (Android only)
Add to `android/app/build.gradle`:
```gradle
android {
    defaultConfig {
        multiDexEnabled true
    }
}

dependencies {
    implementation 'com.android.support:multidex:1.0.3'
}
```

### Web Setup (Optional)
1. In Firebase Console, go to Project Settings > General
2. Click "Add app" and select Web
3. Enter your app nickname
4. Copy the configuration and update `lib/firebase_options.dart`

## 6. Configure SHA Keys (Android Production)

For production Android builds, you need to add your SHA keys:

1. Get your debug SHA key:
   ```bash
   cd android
   ./gradlew signingReport
   ```

2. For release builds, generate a release keystore and get its SHA key
3. Add both SHA keys in Firebase Console > Project Settings > General > Your apps > Android app > SHA certificate fingerprints

## 7. Test the Implementation

1. **For Development**: Use the test phone numbers you configured
2. **For Production**: Use real phone numbers

### Testing with Test Numbers
1. Run your app
2. Go to the login screen
3. Enter a test phone number (e.g., `(555) 555-1234`)
4. When prompted, enter the test verification code (`123456`)
5. You should be signed in successfully

### Testing with Real Numbers
1. Ensure you've completed the production setup steps
2. Use a real phone number
3. Check your SMS for the verification code
4. Enter the code to complete authentication

## 8. Security Rules (Optional)

If you plan to use Firestore or other Firebase services, set up appropriate security rules in the Firebase Console.

## 9. Troubleshooting

### Common Issues

1. **"App not authorized" error**:
   - Check that your SHA keys are correctly configured (Android)
   - Verify your bundle ID is correct (iOS)

2. **SMS not received**:
   - Check that SMS authentication is enabled
   - Verify the phone number format (+1XXXXXXXXXX)
   - Check your Firebase project's SMS quota

3. **Firebase initialization failed**:
   - Ensure `google-services.json` (Android) and `GoogleService-Info.plist` (iOS) are in the correct locations
   - Verify the configuration in `firebase_options.dart`

4. **"Too many requests" error**:
   - This is Firebase's rate limiting
   - Wait 24 hours or use test phone numbers during development

### Debug Tips
- Check the console logs for detailed error messages
- Use Firebase Console > Authentication > Users to see if accounts are being created
- Test with different phone numbers to isolate issues

## 10. Production Checklist

- [ ] Firebase project created and configured
- [ ] Phone authentication enabled
- [ ] Platform-specific configuration files added
- [ ] SHA keys configured (Android)
- [ ] Bundle ID verified (iOS)
- [ ] App tested with real phone numbers
- [ ] Security rules configured (if using other Firebase services)
- [ ] SMS quota limits understood

## Support

If you encounter issues:
1. Check the [Firebase Documentation](https://firebase.google.com/docs/auth/flutter/phone-auth)
2. Review the [FlutterFire GitHub repository](https://github.com/firebase/flutterfire)
3. Check the console logs for specific error messages

---

**Note**: The current implementation includes fallback to anonymous authentication if users prefer not to provide their phone number. This maintains app functionality while encouraging phone number verification for a better user experience.
