# JJ Global

A **view-only** app for Android and iPhone that brings the JJ Excel files in Google Drive
together in one place. You keep the files as `.xlsx` in Drive and keep editing them in Excel
as usual. The app reads them and **can never change them**.

It reads the `MOBILE APP - J.J GLOBAL` folder (inside `2026`). That folder has one folder
per company, **`JJ ENTERPRISES`** and **`ROYAL ENTERPRISES`**, and each company folder has six
sub folders. Switch company at the top of the side menu (☰). The menu and Home cards use the
same six names:

| Folder | What the app shows |
|---|---|
| `WEEKLY PAYSLIP` | every weekly sheet (`12.12.2026`, ...): each worker's slip for the week |
| `SALES` | the Sales Register of each month (`NOVEMBER.xlsx`, ...) |
| `PURCHASE` | the purchase details of each month |
| `PRODUCT` | the Product Report of each month |
| `MONTHLY PAYSLIP` | every monthly salary block ("DECEMBER SALARY ON 05.01.2026") |
| `LEDGER DETAILS` | the LEDGER DETAILS sheet, month by month |

A company or folder that doesn't exist in Drive yet shows as empty, so Royal Enterprises
starts empty and fills in as its files are added. (Until `JJ ENTERPRISES` is made, the six
folders sitting directly in `MOBILE APP - J.J GLOBAL` count as JJ Enterprises.)

**New files are picked up by themselves.** The app reads every Excel file in each folder,
so uploading a new month, adding a new weekly sheet or editing a file is enough: pull down
to refresh. Google Sheets files in these folders are read too.

**Nothing is shown twice.** If the same week or month is in two files or two sheets, the
app shows it once and lists a note ("1 note about the Excel files") saying which one it
kept, so the Excel file can be fixed. Exact copies are dropped without a note.

**What it shows** (pick the month at the top; every screen follows it)
- **Home:** one card per folder for the month. When a folder has no data for that month yet,
  the card says which month is its latest. A bar compares sales with purchases.
- **Side menu (☰):** Home, the six folders, Settings.
- **WEEKLY PAYSLIP:** the weeks ending in the month, net salary for the week, salary + OT,
  daily wages and advance cut, and every worker. Tap a worker for the full slip (daily
  salary, night and OT salary, wages taken each day, advance and balance advance) and
  **All weeks of this worker**.
- **SALES / PURCHASE / PRODUCT:** totals with GST, invoices and bills by date, customers and
  suppliers, products by category. Bills that don't add up are marked **Check**.
- **MONTHLY PAYSLIP:** total salary, wages taken, advance cut and to pay, grouped like the
  sheet (Admin Office, Staffs). Tap a person for every column and **All months of this
  person**.
- **LEDGER DETAILS:** the locker balance, money in and out, every entry with its running
  balance.
- When a folder has no data for the chosen month, the screen offers its latest month.
- It works offline with the last copy it downloaded. Pull down to refresh.

## How it gets the files (Google Drive, read-only)

```
Excel files in Google Drive  -->  small Google script in YOUR account  -->  app
(MOBILE APP - J.J GLOBAL)         (read-only Drive access, needs your secret key)
```

The script is in [`apps_script/Code.gs`](apps_script/Code.gs). The app asks it for one
folder at a time (`?company=JJ ENTERPRISES&folder=SALES`) and gets every Excel file in it. It runs under your Google account with **read-only** Drive permission and only
answers when it gets your secret key.

## One-time setup (about 10 minutes)

### 1. Create or update the Google script
1. On a computer, open <https://script.google.com> while signed in to the Google account
   that has the `2026` folder. Open your existing project (or click **New project**).
2. Delete what's in `Code.gs` and paste in everything from
   [`apps_script/Code.gs`](apps_script/Code.gs).
3. **ROOT_FOLDER_ID:** open the `MOBILE APP - J.J GLOBAL` folder in Google Drive. Copy the last part of the
   address (after `/folders/`) and paste it in place of `PASTE_ROOT_FOLDER_ID_HERE`.
4. **SECRET_KEY:** replace `PASTE_YOUR_SECRET_KEY_HERE` with your key of 20 or more letters
   and numbers (keep the one you already use, if you have one).
5. Click **Save**. Choose `testSetup` in the function menu and click **Run**. If Google asks
   for permission: choose your account, then **Advanced > Go to (project name) > Allow**.
   The log should list the Excel files it found in each folder.
6. Publish it:
   - **Already deployed before?** Click **Deploy > Manage deployments**, click the pencil,
     set **Version: New version**, then **Deploy**. The link stays the same.
   - **First time?** Click **Deploy > New deployment**, click the gear, pick **Web app**, set
     **Execute as: Me** and **Who has access: Anyone**, click **Deploy** and copy the
     **Web app URL** (it ends in `/exec`).

> "Anyone" only means the app can reach the link without a Google sign-in. Without your
> secret key the link returns nothing.

### 2. Install the app on your Android phone
1. On the phone, open
   <https://github.com/rajkumar611/SALARY_VIEWER_APP/releases/latest> (sign in to GitHub),
   and tap the `JJ-Global-N.apk` file to download it.
2. Open the downloaded file. If Android asks, allow **Install unknown apps** for your
   browser, then tap **Install**.
3. Open **JJ Global**. If it asks, paste the **Web app URL** and your **secret key**, and tap
   **Save and connect**.

### 3. iPhone (web app, no App Store needed)
The same app runs in Safari and installs as an icon on the Home Screen.
1. One time, in this repo on GitHub: **Settings > Pages > Build and deployment > Source:
   GitHub Actions**. Then re-run the latest **Build Android APK** run in the **Actions** tab
   (or push any change to `main`).
2. On the iPhone, open <https://rajkumar611.github.io/SALARY_VIEWER_APP/> in **Safari**.
3. Tap **Share** (the square with the arrow), then **Add to Home Screen**, then **Add**.
4. Open **JJ Global** from the Home Screen and enter the same **Web app URL** and
   **secret key** as on Android.

Updates reach the iPhone by themselves: every push to `main` republishes the web app.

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

### Next year
Keep using the same `MOBILE APP - J.J GLOBAL` folder and add the new files to its sub
folders. If you make a new folder for 2027 instead (with the same six sub folders), put its
ID in `ROOT_FOLDER_ID` and deploy a new version.

## For developers

Flutter app. `lib/xlsx_reader.dart` is a small read-only .xlsx parser;
`lib/registers.dart` reads Sales, Purchase and Product (columns found by header text);
`lib/payslips.dart` reads the weekly and monthly payslips; `lib/ledger.dart` reads LEDGER
DETAILS; `lib/jj_data.dart` merges every file of a folder and keeps each week or month once;
`lib/main.dart` holds the side menu and month picker.
Test against the real files: put `sales.xlsx`, `purchase.xlsx`, `product.xlsx`,
`ledger.xlsx`, `weekly.xlsx` and `monthly.xlsx` in a folder and run
`REAL_DIR=<folder> flutter test` (add `SHOTS=<flutter root> ... --update-goldens` to write
screenshots to `test/shots/`, which is not committed).
iPhone: the same code builds for iOS with `flutter build ipa` on a Mac with an Apple
Developer account.
