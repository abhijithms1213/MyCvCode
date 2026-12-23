import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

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
    final payment = uri.scheme == 'upi' || uri.scheme == 'gpay';
    final copyValue = email
        ? uri.path
        : payment
        ? _upi
        : uri.toString();
    var message = email
        ? 'No email app could open this address.'
        : payment
        ? 'Could not open a payment app.'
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
            label: payment ? 'Copy UPI ID' : 'Copy',
            onPressed: () => Clipboard.setData(ClipboardData(text: copyValue)),
          ),
        ),
      );
  }

  Future<void> _coffee(BuildContext context) async {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final params = {
      'pa': _upi,
      'pn': _name,
      'am': '100.00',
      'cu': 'INR',
      'tn': 'Coffee for MyCvCode',
      'tr': 'MYCV${DateTime.now().microsecondsSinceEpoch}',
    };
    final query = params.entries
        .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
        .join('&');
    final uri = Uri.parse('${ios ? "gpay://upi/pay" : "upi://pay"}?$query');
    if (ios) {
      await _open(context, uri);
      return;
    }
    try {
      final result = await const MethodChannel(
        'mycvcode/support',
      ).invokeMethod<Object>('openGooglePay', uri.toString());
      if (!context.mounted || result == true || result == 'busy') return;
      if (result != 'unavailable' && result != false) {
        final message = switch (result) {
          'reported' =>
            'Google Pay reported success. Check your payment history for confirmation.',
          'pending' => 'Payment pending. Check Google Pay before trying again.',
          'failed' =>
            'Google Pay reported a failed payment. Check your payment history before retrying.',
          _ =>
            'Google Pay closed without a result. Check your payment history before retrying.',
        };
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
        return;
      }
    } on MissingPluginException {
      // Use the generic launcher if the dedicated channel is unavailable.
    } on PlatformException {
      // Offer the system UPI chooser below.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Google Pay is unavailable.'),
        action: SnackBarAction(
          label: 'Other UPI app',
          onPressed: () {
            if (context.mounted) _open(context, uri);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                const Divider(),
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
