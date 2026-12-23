# CV Studio

Run `flutter pub get`, then `flutter run` with your Android or iOS device selected.

Use **Paste** to replace the editor contents with a complete single-file pdfLaTeX document and choose **Generate PDF**. Review the online compilation prompt. Use the share icon to download the current result or open the system share sheet on mobile. On small screens, switch between Editor and PDF preview.

The bundled sample and its PDF are in assets/. Edited source lives in memory only. Keep a separate copy before reloading or closing the app.

Compilation sends the complete source to https://latex.ytotech.com/builds/sync after confirmation. Avoid confidential material. Service limits and package availability apply. External files and custom fonts are not uploaded. Web preview uses PDF.js loaded from unpkg.com.

Run `flutter analyze` and `flutter test` to check the project.
