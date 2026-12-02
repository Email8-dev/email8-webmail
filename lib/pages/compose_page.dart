// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Email8:Webmail
// SPDX-License-Identifier: Apache-2.0

// Compose (story 6.1) - draft via Email/set then submit via
// EmailSubmission/set over JMAP.

import 'package:flutter/material.dart';
import '../app_context.dart';
import '../services.dart';
import '../theme.dart';

class ComposePage extends StatefulWidget {
  const ComposePage({super.key});

  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  final _to = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final appContext = WebmailContextProvider.of(context);
    final services = appContext?.services;
    if (services == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      // 0. Resolve the drafts mailbox. The store keys mailboxes by UUID, so
      //    a placeholder role name is rejected as an unknown mailbox and the
      //    whole Email/set fails.
      final draftsId = await _draftsMailboxId(services);
      if (draftsId == null) throw Exception('no drafts mailbox found');

      // 1. Create the draft email.
      final draftResponses = await services.jmap([
        [
          'Email/set',
          {
            'create': {
              'draft': {
                'mailboxIds': {draftsId: true},
                'from': [{'email': appContext!.auth.user?.email ?? ''}],
                'to': [
                  for (final addr in _to.text.split(','))
                    if (addr.trim().isNotEmpty) {'email': addr.trim()}
                ],
                'subject': _subject.text,
                'keywords': {r'$draft': true},
                'bodyValues': {'body': {'value': _body.text}},
              },
            },
          },
          'e0',
        ],
      ]);
      String? draftId;
      for (final r in draftResponses) {
        if (r is List && r.length > 1 && r[0] == 'Email/set') {
          final created = jsonMap(jsonMap(r[1])['created']);
          draftId = jsonMap(created['draft'])['id'] as String?;
        }
      }
      if (draftId == null) throw Exception('draft creation failed');

      // 2. Submit the draft (EmailSubmission/set, onSuccessDestroyEmail
      // clears the $draft keyword).
      final submit = await services.jmap(
        [
          [
            'EmailSubmission/set',
            {
              'create': {
                'send': {
                  'emailId': draftId,
                  'identityId': null,
                  'onSuccessDestroyEmail': ['#drafts'],
                },
              },
            },
            's0',
          ],
        ],
        // RFC 8620 §3.2: every method's capability URI MUST appear in `using`.
        // The submission capability was missing, so the store refused the
        // call outright ("a capability was used that was not in the using
        // array") and no message was ever queued.
        using: const [
          'urn:ietf:params:jmap:core',
          'urn:ietf:params:jmap:mail',
          'urn:ietf:params:jmap:submission',
        ],
      );
      // RFC 8620 §3.6: a failed method reports itself in the SAME response
      // tuple, as `["error", {...}]` or via `notCreated`. Reporting "Message
      // sent" without looking let a rejected submission look like a
      // successful send, which is the worst possible outcome for the user.
      String? submitError;
      for (final r in submit) {
        if (r is List && r.isNotEmpty && r[0] == 'error') {
          submitError = jsonMap(r[1])['description']?.toString() ??
              jsonMap(r[1])['type']?.toString();
        }
        if (r is List && r.length > 1 && r[0] == 'EmailSubmission/set') {
          final notCreated = jsonMap(jsonMap(r[1])['notCreated']);
          if (notCreated.isNotEmpty) {
            final first = jsonMap(notCreated.values.first);
            submitError = first['description']?.toString() ??
                first['type']?.toString() ??
                'submission rejected';
          }
        }
      }
      if (submitError != null) throw Exception(submitError);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message sent')),
        );
        _to.clear();
        _subject.clear();
        _body.clear();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// The account's drafts mailbox id, resolved from `Mailbox/get` by role.
  ///
  /// The store keys mailboxes by UUID; submitting a placeholder such as the
  /// literal `'drafts'` is rejected as an unknown mailbox, which failed every
  /// send from the UI. Falls back to the first mailbox whose name matches
  /// "drafts" for servers that omit `role`.
  Future<String?> _draftsMailboxId(WebmailServices services) async {
    final boxes = await services.getMailboxes();
    for (final b in boxes) {
      if ((b['role'] as String?) == 'drafts') return b['id'] as String?;
    }
    for (final b in boxes) {
      if (((b['name'] as String?) ?? '').toLowerCase() == 'drafts') {
        return b['id'] as String?;
      }
    }
    return boxes.isEmpty ? null : boxes.first['id'] as String?;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('compose-page'),
      padding: const EdgeInsets.all(Sentin8Spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('compose-to'),
            controller: _to,
            decoration: const InputDecoration(
              labelText: 'To',
              hintText: 'recipient@example.com, other@example.com',
            ),
          ),
          const SizedBox(height: Sentin8Spacing.sm),
          TextField(
            key: const Key('compose-subject'),
            controller: _subject,
            decoration: const InputDecoration(labelText: 'Subject'),
          ),
          const SizedBox(height: Sentin8Spacing.sm),
          Expanded(
            child: TextField(
              key: const Key('compose-body'),
              controller: _body,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              decoration: const InputDecoration(
                labelText: 'Message',
                alignLabelWithHint: true,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: Sentin8Spacing.sm),
            Text(_error!, style: TextStyle(color: Sentin8Colors.error)),
          ],
          const SizedBox(height: Sentin8Spacing.sm),
          FilledButton.icon(
            key: const Key('compose-send'),
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send),
            label: const Text('Send'),
          ),
        ],
      ),
    );
  }
}