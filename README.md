# MyCvCode

Run `flutter pub get`, then `flutter run` with your Android or iOS device selected.

Use **Paste** to replace the editor contents with a complete single-file pdfLaTeX document and choose **Generate PDF**. Review the temporary PDF preview. Edit and regenerate as needed, then tap **Download** to save the current version. On small screens, switch between Editor and PDF preview.

On Android, each confirmed download saves a PDF in **Downloads/MyCvCode** before the optional Gmail handoff. Repeated filenames create separate copies. The share action sends the current PDF to the system share sheet.

The bundled sample and its PDF are in assets/. Edited source lives in memory only. Keep a separate copy before reloading or closing the app.

Compilation removes the first-line PDFNAME header and recognized Gmail block, then sends the remaining LaTeX source to https://latex.ytotech.com/builds/sync when you tap Generate. Avoid confidential material. Service limits and package availability apply. External files and custom fonts are not uploaded. Web preview uses PDF.js loaded from unpkg.com.

Run `flutter analyze` and `flutter test` to check the project.

## Optional Gmail draft

Place the filename on line one and the email after the document.

```latex
% PDFNAME: My_Resume.pdf
\documentclass{article}
\begin{document}
Resume
\end{document}

% GMAIL: ON
% gmail_id: careers@example.com
% subject: 'Job application',
% body: '''
% Dear Hiring Manager,
%
% Please find my resume attached.
% ''',
% END
```

Use `% GMAIL: OFF` followed by `% END` to disable email. The default filename is `resume.pdf`. The Download dialog lets you review the draft and opt in each time. Android opens Gmail with the PDF attached. On iOS, save to Files, then manually attach that PDF in the prefilled Gmail draft. Review the recipient and attachment before tapping Send. The app never sends mail itself.

## Settings and creator links

Public defaults are in `lib/settings.dart`. Optional Dart defines override the profile links (`LINKEDIN_URL`, `INSTAGRAM_URL`, `GITHUB_URL`), email addresses (`CONTACT_EMAIL`, `ALTERNATE_EMAIL`) and receiving UPI address (`UPI_ID`). Missing destinations stay disabled. These values are visible in the distributed app. Never include credentials or payment secrets.

Buy me a coffee reveals and copies the UPI ID. A separate tap opens Google Pay without passing a recipient or amount. Paste the ID manually and verify the recipient.

## Android test builds

Push to `debug` for a debug APK or `release` for a release-mode APK. A push to `main` does not start a build. Merge the changes you want to test into the chosen build branch before pushing.

In GitHub, open **Actions**, select the completed **Android APK** run, and download `MyCvCode-<branch>-<run number>.apk` under **Artifacts**. The workflow requests 14 days of retention.

Both modes use the project's debug signing configuration. Fresh runners can generate different signing keys. Android may require uninstalling a previous test install before installing a new one, which clears app data. Save your work first. Use a dedicated release signing key before distributing production builds.
