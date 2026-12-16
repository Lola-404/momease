import 'dart:developer' as developer;
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/education_model.dart';
import '../../services/education_post_links.dart';
import '../../utils/app_styles.dart';
import '../../widgets/snackbar.dart';

/// MomEase share sheet: compact family recipient list and four external actions.
/// External links require a configured HTTPS App Link / Universal Link domain.
class EducationShareSheet extends StatefulWidget {
  const EducationShareSheet({super.key, required this.resource});

  final EducationResource resource;

  @override
  State<EducationShareSheet> createState() => _EducationShareSheetState();
}

class _EducationShareSheetState extends State<EducationShareSheet> {
  final SupabaseClient db = Supabase.instance.client;

  List<({int linkId, String name, String avatar})> recipients = [];
  bool loading = true;
  int? sendingId;
  bool sharingOutside = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadRecipients();
  }

  Future<void> _loadRecipients() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      dynamic result;
      try {
        result = await db.rpc('get_my_family_chat_links');
      } catch (_) {
        result = null;
      }

      final items = <({int linkId, String name, String avatar})>[];
      final seen = <int>{};
      if (result is List) {
        for (final item in result) {
          if (item is! Map) continue;
          final row = Map<String, dynamic>.from(item);
          final linkId = int.tryParse('${row['caregiver_link_id']}');
          if (linkId == null || !seen.add(linkId)) continue;
          final name = '${row['caregiver_name'] ?? ''}'.trim();
          items.add((linkId: linkId, name: name.isEmpty ? 'Caregiver' : name, avatar: '${row['avatar_url'] ?? ''}'));
        }
      }

      if (items.isEmpty) {
        final link = await db.rpc('my_family_chat_link_id');
        final linkId = int.tryParse('$link');
        if (linkId != null) {
          var name = 'Mother';
          try {
            final partner = await db.rpc('my_family_chat_partner');
            final row = partner is List && partner.isNotEmpty
                ? partner.first
                : partner;
            if (row is Map) {
              final actual = '${row['full_name'] ?? ''}'.trim();
              if (actual.isNotEmpty) name = actual;
            }
          } catch (e) {
            developer.log('Partner name unavailable',
                name: 'MomEase.Share', error: e);
          }
          items.add((linkId: linkId, name: name, avatar: ''));
        }
      }

      // Optional secure public profile RPC, scoped to active family links.
      // Existing family RPC remains the fallback if not yet deployed.
      try {
        final rich = await db.rpc('get_momease_share_recipients');
        if (rich is List && rich.isNotEmpty) {
          items.clear();
          seen.clear();
          for (final entry in rich) {
            if (entry is! Map) continue;
            final row = Map<String, dynamic>.from(entry);
            final linkId = int.tryParse('${row['caregiver_link_id']}');
            if (linkId == null || !seen.add(linkId)) continue;
            final name = '${row['full_name'] ?? ''}'.trim();
            items.add((linkId: linkId,
              name: name.isEmpty ? 'Family member' : name,
              avatar: '${row['avatar_url'] ?? ''}'.trim()));
          }
        }
      } catch (e) {
        developer.log('Family avatars unavailable',
          name: 'MomEase.Share', error: e.runtimeType);
      }

      if (!mounted) return;
      setState(() {
        recipients = items;
        loading = false;
      });
    } catch (e, stackTrace) {
      developer.log('Unable to load share recipients',
          name: 'MomEase.Share', error: e, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        error = 'Unable to load family contacts.';
        loading = false;
      });
    }
  }

  Future<void> _sendToFamily(int linkId) async {
    if (sendingId != null) return;
    final userId = db.auth.currentUser?.id;
    if (userId == null) {
      MomEaseSnackBar.showError(context, message: 'Please sign in to share.');
      return;
    }
    setState(() => sendingId = linkId);
    try {
      await db.from('family_chat_messages').insert({
        'caregiver_link_id': linkId,
        'sender_user_id': userId,
        'message_text':
            'MomEase Learn Post\n${widget.resource.title}\nmomease://learn/${widget.resource.id}',
        'message_type': 'text',
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e, stackTrace) {
      developer.log('Unable to send post',
          name: 'MomEase.Share', error: e, stackTrace: stackTrace);
      if (mounted) {
        MomEaseSnackBar.showError(
            context, message: 'Unable to send. Please try again.');
      }
    } finally {
      if (mounted) setState(() => sendingId = null);
    }
  }

  // Only share an HTTPS link outside the app; no custom-scheme fallback.
  Uri? _getExternalLink() =>
      EducationPostLinks.externalUri(widget.resource.id);


  // Official brand glyphs rendered locally as transparent PNG data.
  // Bundled inline so no pubspec asset registration is necessary.
  Widget _brandIcon(String brand) {
    final String png;
    switch (brand) {
      case 'WhatsApp':
        png = _whatsAppLogo;
        break;
      case 'Instagram':
        png = _instagramLogo;
        break;
      default:
        png = _telegramLogo;
    }
    return Image.memory(base64Decode(png), width: 28, height: 28,
        fit: BoxFit.contain, gaplessPlayback: true);
  }

  // Friendly external share text: HTTPS on its own line for link detection.
  // Keep the fallback directions for recipients whose App Links are not verified.
  String _externalMessage(Uri link) =>
      '💗 MomEase Learn\n\n'
      '📖 ${widget.resource.title}\n\n'
      'Discover helpful pregnancy tips and guidance on MomEase!\n\n'
      '🔗 View this post:\n'
      '$link\n\n'
      '✨ Tap the link to open MomEase.\n'
      'If it does not open, copy this message, log in to MomEase, '
      'and select Open copied post on Home.';

  Future<void> _copyLink() async {
    final link = _getExternalLink();
    if (link == null) {
      MomEaseSnackBar.showError(context, message: 'Sharing link unavailable.');
      return;
    }
    try {
      // Xiaohongshu-style copy: include the title, link, and opening advice.
      await Clipboard.setData(ClipboardData(text: _externalMessage(link)));
      if (mounted) {
        MomEaseSnackBar.showSuccess(context, message: 'Link copied');
      }
    } catch (e, st) {
      developer.log('Copy link failed',
          name: 'MomEase.Share', error: e, stackTrace: st);
      if (mounted) {
        MomEaseSnackBar.showError(context, message: 'Unable to copy link.');
      }
    }
  }

  Future<void> _openPlatform(String platform) async {
    if (sharingOutside) return;
    final link = _getExternalLink();
    if (link == null) {
      MomEaseSnackBar.showError(context, message: 'Sharing link unavailable.');
      return;
    }
    setState(() => sharingOutside = true);

    try {
      final message = _externalMessage(link);
      final encodedText = Uri.encodeComponent(message);
      bool launched = false;
      // A missing app may throw rather than return false, so retain fallback.
      try {
        if (platform == 'WhatsApp') {
          launched = await launchUrl(
            Uri.parse('whatsapp://send?text=$encodedText'),
            mode: LaunchMode.externalApplication,
          );
        // Telegram's tg://msg_url separates url and text and places the URL
        // first in the outgoing message. Use the platform share sheet below
        // with one complete message instead, preserving our authored text.
        }
      } catch (e) {
        developer.log('Platform app unavailable; using native share',
            name: 'MomEase.Share', error: e);
      }

      // Telegram and Instagram use the native picker for a single text body.
      // This is also the fallback when WhatsApp is not installed.
      if (!launched) {
        if (!mounted) return;
        final renderBox = context.findRenderObject() as RenderBox?;
        await SharePlus.instance.share(
          ShareParams(
            text: message,
            subject: 'MomEase Learn',
            sharePositionOrigin: renderBox == null
                ? null
                : renderBox.localToGlobal(Offset.zero) & renderBox.size,
          ),
        );
      }
      // Do not show "Successfully sent": external apps do not confirm delivery.
    } catch (e, stackTrace) {
      developer.log('External share failed',
          name: 'MomEase.Share', error: e, stackTrace: stackTrace);
      if (mounted) {
        MomEaseSnackBar.showError(
            context, message: 'Unable to share. Please try again.');
      }
    } finally {
      if (mounted) setState(() => sharingOutside = false);
    }
  }

  Widget _externalAction({
    required String label,
    required Widget icon,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: sharingOutside ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 28, child: Center(child: icon)),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF65606A),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDAD5DB),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Share with family',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppStyles.navy,
              ),
            ),
            const SizedBox(height: 8),
            if (loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: CircularProgressIndicator(color: AppStyles.pink),
                ),
              )
            else if (error != null)
              Center(
                child: TextButton(
                  onPressed: _loadRecipients,
                  child: Text('$error  Retry'),
                ),
              )
            else if (recipients.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text('No linked family contacts yet.',
                    style: TextStyle(color: Color(0xFF817987))),
              )
            else
              SizedBox(
                height: 116,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: recipients.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, index) {
                    final person = recipients[index];
                    final avatar = Uri.tryParse(person.avatar);
                    final validAvatar = avatar != null &&
                        (avatar.scheme == 'https' || avatar.scheme == 'http');
                    return SizedBox(width: 82, child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: sendingId == null ? () => _sendToFamily(person.linkId) : null,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Stack(alignment: Alignment.center, children: [
                          CircleAvatar(radius: 28,
                            backgroundColor: const Color(0xFFFFE5F1),
                            backgroundImage: validAvatar ? NetworkImage(person.avatar) : null,
                            onBackgroundImageError: validAvatar ? (_, _) {} : null,
                            child: validAvatar ? null : const Icon(
                              Icons.person_outline_rounded, color: AppStyles.pink, size: 26)),
                          if (sendingId == person.linkId)
                            const SizedBox(width: 25, height: 25,
                              child: CircularProgressIndicator(strokeWidth: 2,
                                color: AppStyles.pink)),
                        ]),
                        const SizedBox(height: 8),
                        Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12, color: AppStyles.navy)),
                      ]),
                    ));
                  },
                ),
              ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFE9E2E9)),
            const SizedBox(height: 18),
            const Text(
              'Share outside MomEase',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppStyles.navy,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _externalAction(
                  label: 'WhatsApp',
                  icon: _brandIcon('WhatsApp'),
                  onTap: () => _openPlatform('WhatsApp'),
                ),
                _externalAction(
                  label: 'Instagram',
                  icon: _brandIcon('Instagram'),
                  onTap: () => _openPlatform('Instagram'),
                ),
                _externalAction(
                  label: 'Telegram',
                  icon: _brandIcon('Telegram'),
                  onTap: () => _openPlatform('Telegram'),
                ),
                _externalAction(
                  label: 'Copy link',
                  icon: const Icon(Icons.link_rounded,
                      color: AppStyles.navy, size: 25),
                  onTap: _copyLink,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const String _whatsAppLogo =
    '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'
    'YII=';

const String _instagramLogo =
    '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';

const String _telegramLogo =
    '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';
