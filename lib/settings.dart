import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'privacy_policy.dart';
import 'feedback_screen.dart';

const _name = 'Abhijith MS';
const _linkedin = String.fromEnvironment(
  'LINKEDIN_URL',
  defaultValue: 'https://www.linkedin.com/in/abhijithms1213/',
);
const _email = String.fromEnvironment(
  'CONTACT_EMAIL',
  defaultValue: 'abhijith1213a@gmail.com',
);
const _instagram = String.fromEnvironment(
  'INSTAGRAM_URL',
  defaultValue: 'https://www.instagram.com/jithology/',
);
const _upi = String.fromEnvironment(
  'UPI_ID',
  defaultValue: 'abhijith1213a@okaxis',
);

const _github = String.fromEnvironment(
  'GITHUB_URL',
  defaultValue: 'https://github.com/abhijithms1213',
);
const _alternateEmail = String.fromEnvironment(
  'ALTERNATE_EMAIL',
  defaultValue: 'abhijithms1213@gmail.com',
);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onThemeChanged});
  final ValueChanged<bool> onThemeChanged;

  Future<void> _open(BuildContext context, Uri uri) async {
    final email = uri.scheme == 'mailto';
    final copyValue = email ? uri.path : uri.toString();
    var message = email
        ? 'No email app could open this address.'
        : 'Could not open this link in a browser.';
    const missing = 'Link launcher missing. Install a fresh build of MyCvCode.';
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } on MissingPluginException {
      message = missing;
    } on PlatformException catch (error) {
      if (error.code == 'channel-error') message = missing;
      debugPrint('Link launcher failed: ${error.code}');
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'Copy',
            onPressed: () => Clipboard.setData(ClipboardData(text: copyValue)),
          ),
        ),
      );
  }

  Future<void> _coffee(BuildContext context) async {
    var copied = false;
    try {
      await Clipboard.setData(const ClipboardData(text: _upi));
      copied = true;
    } on PlatformException {
      // The ID remains selectable if clipboard access is restricted.
    }
    if (!context.mounted) return;
    final messenger = GlobalKey<ScaffoldMessengerState>();
    if (copied) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        messenger.currentState?.showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: Duration(milliseconds: 1200),
            width: 180,
            elevation: 0,
            shape: StadiumBorder(),
            content: Text('UPI ID copied', textAlign: TextAlign.center),
          ),
        );
      });
    }
    final open = await showDialog<bool>(
      context: context,
      builder: (dialog) => ScaffoldMessenger(
        key: messenger,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.pop(dialog, false),
                ),
              ),
              AlertDialog(
                icon: const Icon(Icons.local_cafe_outlined),
                title: const Text('Buy me a coffee'),
                scrollable: true,
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(copied ? 'UPI ID' : 'Select and copy this UPI ID'),
                    const SizedBox(height: 8),
                    const SelectableText(
                      _upi,
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Paste the ID in Google Pay and verify the recipient before sending ₹100.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('Close'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('Open Google Pay'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted || open != true) return;
    try {
      final opened = defaultTargetPlatform == TargetPlatform.iOS
          ? await launchUrl(
              Uri.parse('gpay://'),
              mode: LaunchMode.externalApplication,
            )
          : await const MethodChannel(
              'mycvcode/support',
            ).invokeMethod<bool>('openGooglePay');
      if (opened == true) return;
    } on PlatformException {
      // The app may be unavailable on this device.
    } on MissingPluginException {
      // Older installations may lack the native launcher.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open Google Pay. Open your UPI app manually.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                SwitchListTile(
                  title: const Text('Dark mode'),
                  secondary: const Icon(Icons.dark_mode_outlined),
                  value: theme.brightness == Brightness.dark,
                  onChanged: onThemeChanged,
                ),
                ListTile(
                  leading: const Icon(Icons.school_outlined),
                  title: const Text('How to use MyCvCode'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, true),
                ),
                ListTile(
                  leading: const Icon(Icons.feedback_outlined),
                  title: const Text('Complaints & feedback'),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: _email.isNotEmpty,
                  onTap: _email.isEmpty
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const FeedbackScreen(email: _email),
                          ),
                        ),
                ),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (pageContext) => PrivacyPolicyScreen(
                        developer: _name,
                        email: _email,
                        onContact: () => _open(
                          pageContext,
                          Uri(scheme: 'mailto', path: _email),
                        ),
                      ),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('About'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute<void>(builder: _buildAbout)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAbout(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final mobile =
        !kIsWeb &&
        [
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform);
    Widget contact(
      IconData icon,
      String title,
      String link, {
      bool email = false,
    }) {
      final uri = email
          ? Uri(scheme: 'mailto', path: link)
          : Uri.tryParse(link);
      final ready =
          link.isNotEmpty && uri != null && (email || uri.scheme == 'https');
      return ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(
          ready ? link.replaceFirst('https://', '') : 'Not configured',
        ),
        trailing: ready ? const Icon(Icons.open_in_new, size: 18) : null,
        enabled: ready,
        onTap: ready ? () => _open(context, uri) : null,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const SizedBox(height: 16),
                Center(
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: colors.primaryContainer,
                    child: Text(
                      'AM',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const Text(
                  'Developer of MyCvCode',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Text('Connect with me', style: theme.textTheme.titleMedium),
                Card.outlined(
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      contact(Icons.work_outline, 'LinkedIn', _linkedin),
                      contact(Icons.code, 'GitHub', _github),
                      contact(
                        Icons.mail_outline,
                        'Gmail · Resume contact',
                        _email,
                        email: true,
                      ),
                      contact(
                        Icons.alternate_email,
                        'Alternative Gmail',
                        _alternateEmail,
                        email: true,
                      ),
                      contact(
                        Icons.camera_alt_outlined,
                        'Instagram',
                        _instagram,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.local_cafe_outlined),
                  label: const Text('Buy me a coffee'),
                  onPressed: mobile && _upi.isNotEmpty
                      ? () => _coffee(context)
                      : null,
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
