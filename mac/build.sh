#!/bin/sh
# Joins the shared Heed engine files (../src) into one file for the Mac app, then builds it.
# The Mac app runs exactly the same logic as the web page, through Apple's JavaScriptCore.
set -e
cd "$(dirname "$0")"
S=../src
mkdir -p Sources/HeedMac/Resources   # not in git, so a fresh copy does not have it yet
cat $S/data/psl-data.js $S/psl.js $S/data/confusables-data.js $S/lookalike.js $S/link-check.js \
    $S/message-check.js $S/summary.js $S/data/tldr-data.js $S/paste-check.js $S/vendor/libphonenumber.js $S/phone-check.js $S/guide.js $S/header-check.js $S/runner.js $S/zip-check.js > Sources/HeedMac/Resources/engine.js
printf '\nfunction heedRunJSON(t,m){return JSON.stringify(HeedRun.run(t,m||undefined));}\nfunction heedPlanText(){return HeedGuide.planText();}\nfunction heedAfterJSON(){return JSON.stringify(HeedGuide.AFTER);}\nfunction heedAskText(s){return HeedGuide.askText(s);}\nfunction heedZipJSON(t,n){return JSON.stringify(HeedZip.checkZipText(t,n));}\nfunction heedNudge(t){return HeedMessage.nudge(t);}\n' >> Sources/HeedMac/Resources/engine.js
swift build "$@"
