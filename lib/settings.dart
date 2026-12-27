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
    try {
      final opened = await const MethodChannel(
        'mycvcode/support',
      ).invokeMethod<bool>('openGooglePay', {'upi': _upi, 'amount': '100'});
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
                const SizedBox(height: 24),

                Text(
                  'About me',
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8),

                Text(
                  "I'm a Full-Stack Developer from Kerala "
                  "I'm passionate about building simple, meaningful applications "
                  "that solve everyday problems. I enjoy exploring new technologies, "
                  "creating independent projects, and turning ideas into useful "
                  "digital experiences.",
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),

                const SizedBox(height: 24),
                Center(
                  child: Column(
                    children: [
                      Text(
                        'Connect with me',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),

                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        children: [
                          contactText('LinkedIn', _linkedin, context),
                          const Text('·'),
                          contactText('GitHub', _github, context),
                          const Text('·'),
                          contactText('Instagram', _instagram, context),
                        ],
                      ),

                      const SizedBox(height: 12),

                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        children: [
                          contactText('Email', _email, context, email: true),
                          const Text('·'),
                          contactText(
                            'Alternative email',
                            _alternateEmail,
                            context,
                            email: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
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

Widget contactText(
  String label,
  String url,
  BuildContext context, {
  bool email = false,
}) {
  return InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: () async {
      final uri = Uri.parse(email ? 'mailto:$url' : url);

      await launchUrl(uri, mode: LaunchMode.externalApplication);
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}
