# CV Studio

Run `flutter pub get`, then `flutter run` with your Android or iOS device selected.

Use **Paste** to replace the editor contents with a complete single-file pdfLaTeX document and choose **Generate PDF**. Review the online compilation prompt. Use the share icon to download the current result or open the system share sheet on mobile. On small screens, switch between Editor and PDF preview.

On Android, each confirmed generation saves a PDF in **Downloads/MyCvCode** before the optional Gmail handoff. Repeated filenames create separate copies. The share action sends the current PDF to the system share sheet.

The bundled sample and its PDF are in assets/. Edited source lives in memory only. Keep a separate copy before reloading or closing the app.

Compilation removes the first-line PDFNAME header and recognized Gmail block, then sends the remaining LaTeX source to https://latex.ytotech.com/builds/sync after confirmation. Avoid confidential material. Service limits and package availability apply. External files and custom fonts are not uploaded. Web preview uses PDF.js loaded from unpkg.com.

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

Use `% GMAIL: OFF` followed by `% END` to disable email. The default filename is `resume.pdf`. The Generate dialog lets you review the draft and opt in each time. Android opens Gmail with the PDF attached. On iOS, save to Files, then manually attach that PDF in the prefilled Gmail draft. Review the recipient and attachment before tapping Send. The app never sends mail itself.
