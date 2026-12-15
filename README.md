# JJ Accounts app (Weekly Salary + Ledger)

A **view-only** Android app (iPhone later) for two Excel files: the weekly salary report,
`WEEKLY SAL REPORT 2026.xlsx`, and the **LEDGER DETAILS** sheet of
`JJ DAILY EXP, ATTENDANCE 2026.xlsx`. You keep the file as `.xlsx` in Google Drive and keep
editing it in Excel as usual. The app reads it and **can never change it**.

**What it shows**
- **Weeks tab:** pick any week (the latest opens first, use the arrows or tap the date).
  You see the total salary, workers present, amount earned and advance plus daily taken,
  then one card per worker (grouped by Tray, Pouch and Wood section) with rate, days,
  earned, taken and **balance**. Negative balances are red. Tap a worker to see every
  column of their row.
- **Workers tab:** every worker across the year. Tap one to see all their weeks and totals.
- **Ledger tab:** one month of the LEDGER DETAILS sheet at a time (the latest opens first).
  At the top: locker balance, money in (credit) and money out (debit). Below: every entry,
  newest first, grouped by date, green for money in and red for money out, with who
  handled it. Tap an entry to see its full row. Dates that Excel saved with day and month
  swapped are shown correctly.
- If the Excel TOTAL row doesn't match the sum of the workers, the app shows a warning.
- It works offline with the last copy it downloaded. Pull down to refresh.

## How it gets the file (Google Drive, read-only)

```
Excel .xlsx in Google Drive  -->  small Google script in YOUR account  -->  app
                                  (read-only Drive access, needs your secret key)
```

The script is in [`apps_script/Code.gs`](apps_script/Code.gs). It serves the salary file by
default and the ledger file when the app adds `?file=ledger`. It runs under your
Google account with **read-only** Drive permission and only answers when it gets your
secret key.

## One-time setup (about 10 minutes)

### 1. Create the Google script
1. On a computer, open <https://script.google.com> while signed in to the Google account
   that has the Excel file. Click **New project** and name it `Weekly Salary link`.
2. Delete what's in `Code.gs` and paste in everything from
   [`apps_script/Code.gs`](apps_script/Code.gs).
3. **FILE_ID:** in Google Drive, right-click the Excel file and choose **Share > Copy link**.
   The link looks like `https://drive.google.com/file/d/1AbC...xyz/view`. Copy the part
   between `/d/` and `/view` and paste it in place of `PASTE_FILE_ID_HERE`. Do the same for
   `JJ DAILY EXP, ATTENDANCE 2026.xlsx` and paste its ID in place of `PASTE_LEDGER_FILE_ID_HERE`.
4. **SECRET_KEY:** replace `PASTE_YOUR_SECRET_KEY_HERE` with your own key of 20 or more
   letters and numbers, for example `JJ1salary2026viewKeyQ7`. Don't reuse a password.
5. Click **Save**. Choose `testSetup` in the function menu and click **Run**. Google asks
   for permission: choose your account, then **Advanced > Go to Weekly Salary link >
   Allow**. (Google shows this warning for every personal script.) The log should say
   `OK: found "WEEKLY SAL REPORT 2026.xlsx"`.
6. Click **Deploy > New deployment**. Click the gear and pick **Web app**. Set
   **Execute as: Me** and **Who has access: Anyone**, then click **Deploy**.
   Copy the **Web app URL** (it ends in `/exec`).

> "Anyone" only means the app can reach the link without a Google sign-in. Without your
> secret key the link returns nothing.

### 2. Install the app on your Android phone
1. On the phone, open
   <https://github.com/rajkumar611/SALARY_VIEWER_APP/releases/latest> (sign in to GitHub),
   and tap the `WeeklySalary-N.apk` file to download it.
2. Open the downloaded file. If Android asks, allow **Install unknown apps** for your
   browser, then tap **Install**.
3. Open **Weekly Salary**, paste the **Web app URL** and your **secret key**, and tap
   **Save and connect**.

### Updating the app
Each change pushed to `main` builds a new APK automatically (the **Actions** tab). Install
the newest one from **Releases** over the old one. Your settings are kept.

### Keep updates installing smoothly (optional, recommended)
Android only installs an update over the old app if both are signed with the same key.
Until you add your own key, each build uses a temporary key, so to update you must
**uninstall the old app first** and type the link and key again. To fix this once:
1. On a computer with Java, run
   `keytool -genkeypair -keystore upload-keystore.jks -alias salary -keyalg RSA -keysize 2048 -validity 10000`
   and choose a password. Keep this file and password safe and private.
2. Convert it to text: `base64 -w0 upload-keystore.jks` (Mac: `base64 -i upload-keystore.jks`;
   Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks"))`).
3. In this repo, go to **Settings > Secrets and variables > Actions > New repository secret**
   and add `ANDROID_KEYSTORE_B64` (the text from step 2), `ANDROID_KEYSTORE_PASSWORD`
   and `ANDROID_KEY_ALIAS` (`salary`).
4. Re-run the build in the **Actions** tab, then uninstall the old app once and install the
   new APK. After that, every update installs straight over the old app.

### If you move or replace the Excel file
If the file gets a new Drive link (for example, you upload a new copy instead of updating
the old one), put the new ID in `FILE_ID`. Then go to **Deploy > Manage deployments > Edit
> Version: New version > Deploy**. The URL stays the same. For next year's file, do the
same with the 2027 file's ID.

## For developers

Flutter app: `lib/xlsx_reader.dart` (a small read-only .xlsx parser),
`lib/report.dart` (turns weekly sheets into weeks, sections and workers),
`lib/screens.dart` (the UI).
Test against a real file: `XLSX=/path/to/file.xlsx flutter test`.
iPhone: the same code builds for iOS with `flutter build ipa` on a Mac with an Apple
Developer account.
