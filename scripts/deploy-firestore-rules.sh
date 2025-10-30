#!/bin/bash

# Deploy Firestore Security Rules to Firebase
# This script handles Node.js compatibility issues and provides fallback options

set -e  # Exit on any error

# Firebase project ID
PROJECT_ID="storyshare-audiorecorder"

echo "🔥 Deploying Firestore Security Rules..."

# Check if Firebase CLI is available in PATH
if ! command -v firebase &> /dev/null; then
    # Try common Firebase CLI installation paths
    if [ -f "/opt/homebrew/bin/firebase" ]; then
        FIREBASE_CLI="/opt/homebrew/bin/firebase"
        echo "📍 Found Firebase CLI at: $FIREBASE_CLI"
    elif [ -f "/usr/local/bin/firebase" ]; then
        FIREBASE_CLI="/usr/local/bin/firebase"
        echo "📍 Found Firebase CLI at: $FIREBASE_CLI"
    else
        echo "❌ Firebase CLI is not installed."
        echo "📦 Install it with: npm install -g firebase-tools"
        echo "🔗 Or visit: https://firebase.google.com/docs/cli#install_the_firebase_cli"
        exit 1
    fi
else
    FIREBASE_CLI="firebase"
fi

# Check Node.js version compatibility
NODE_VERSION=$(node --version | cut -d'v' -f2 | cut -d'.' -f1)
if [ "$NODE_VERSION" -lt 20 ]; then
    echo "⚠️  Warning: Node.js version $NODE_VERSION detected, Firebase CLI v14+ requires Node.js 20+"
    echo "🔧 Trying to use compatible Node.js version..."
    
    # Try to use Node.js 20+ if available via nvm
    if command -v nvm &> /dev/null; then
        echo "📦 Using nvm to switch to Node.js 20..."
        export NVM_DIR="$HOME/.nvm"
        [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
        
        # Try to use Node 20 if available
        if nvm list | grep -q "v20"; then
            nvm use 20
            echo "✅ Switched to Node.js $(node --version)"
        else
            echo "❌ Node.js 20+ not found via nvm"
            echo "📦 Install with: nvm install 20"
            echo "🔗 Manual deployment required - see DEPLOY_RULES_MANUALLY.md"
            exit 1
        fi
    else
        echo "❌ Node.js version incompatibility detected"
        echo "📦 Please upgrade Node.js to version 20+ or use nvm"
        echo "🔧 Homebrew: brew install node@20"
        echo "🔧 NVM: nvm install 20 && nvm use 20"
        echo "🔗 Manual deployment required - see DEPLOY_RULES_MANUALLY.md"
        exit 1
    fi
fi

# Verify we're in the correct directory
if [ ! -f "pubspec.yaml" ]; then
    echo "❌ Error: pubspec.yaml not found"
    echo "📁 Please run this script from the project root directory"
    exit 1
fi

# Check if firestore.rules exists
if [ ! -f "firestore.rules" ]; then
    echo "❌ Error: firestore.rules file not found"
    echo "📁 Make sure firestore.rules exists in the project root"
    exit 1
fi

# Check if firebase.json exists, if not create a basic one
if [ ! -f "firebase.json" ]; then
    echo "📝 Creating firebase.json configuration..."
    cat > firebase.json << EOF
{
  "firestore": {
    "rules": "firestore.rules"
  }
}
EOF
fi

# Check if user is logged in to Firebase
echo "🔐 Checking Firebase authentication..."
if ! $FIREBASE_CLI projects:list &> /dev/null; then
    echo "❌ Not logged in to Firebase"
    echo "🔑 Please run: firebase login"
    exit 1
fi

# Verify project exists
echo "🔍 Verifying project access..."
if ! $FIREBASE_CLI projects:list | grep -q "$PROJECT_ID"; then
    echo "❌ Project '$PROJECT_ID' not found or no access"
    echo "🔍 Available projects:"
    $FIREBASE_CLI projects:list
    exit 1
fi

# Deploy Firestore rules
echo "🚀 Deploying Firestore Security Rules to project: $PROJECT_ID"
echo "📋 Rules file: firestore.rules"

# Show a preview of what will be deployed
echo "📄 Rule preview (first 10 lines):"
head -10 firestore.rules | sed 's/^/    /'

echo ""
echo "🚀 Deploying now..."

if $FIREBASE_CLI deploy --only firestore:rules --project "$PROJECT_ID"; then
    echo ""
    echo "✅ Firestore Security Rules deployed successfully!"
    echo "🔒 Your database is now secured with the updated rules"
    echo "📱 Your Flutter app permissions should now work correctly"
    echo "🔗 View rules in console: https://console.firebase.google.com/project/$PROJECT_ID/firestore/rules"
else
    echo ""
    echo "❌ Deployment failed!"
    echo "🔧 Try manual deployment using Firebase Console:"
    echo "   1. Go to: https://console.firebase.google.com/project/$PROJECT_ID/firestore/rules"
    echo "   2. Copy rules from: firestore.rules"
    echo "   3. Paste and publish"
    echo "📖 See: DEPLOY_RULES_MANUALLY.md"
    exit 1
fi
