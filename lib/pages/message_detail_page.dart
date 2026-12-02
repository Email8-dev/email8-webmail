// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Email8:Webmail
// SPDX-License-Identifier: Apache-2.0

// Message detail (story 6.1) - Email/get with bodyValues over JMAP.

import 'package:flutter/material.dart';
import '../app_context.dart';
import '../services.dart';
import '../theme.dart';

class MessageDetailPage extends StatefulWidget {
  final String emailId;
  const MessageDetailPage({super.key, required this.emailId});

  @override
  State<MessageDetailPage> createState() => _MessageDetailPageState();
}

class _MessageDetailPageState extends State<MessageDetailPage> {
  Map<String, dynamic>? _message;
  String? _body;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final appContext = WebmailContextProvider.of(context);
    final services = appContext?.services;
    if (services == null) return;
    try {
      final responses = await services.jmap([
        [
          'Email/get',
          {
            'ids': [widget.emailId],
            'properties': [
              'id', 'subject', 'from', 'to', 'cc', 'receivedAt', 'sentAt',
              'keywords', 'hasAttachment', 'preview',
            ],
            // Ask for the decoded text body in the SAME call. Without these
            // the server returns no `bodyValues` and the page has nothing to
            // render below the header.
            'bodyProperties': ['partId', 'type', 'charset'],
            'fetchTextBodyValues': true,
            'fetchHTMLBodyValues': false,
          },
          'g0',
        ],
      ]);
      Map<String, dynamic>? msg;
      String? body;
      for (final r in responses) {
        if (r is! List || r.length < 2) continue;
        final args = jsonMap(r[1]);
        if (r[0] == 'Email/get' && jsonList(args['list']).isNotEmpty) {
          final list = jsonMapList(args['list']);
          msg = list.first;
        }
      }
      // Render the decoded text body when the server sent one, and fall back
      // to the stored preview for messages whose body is HTML-only (the page
      // does not render HTML) or not yet available.
      final bodyValues = jsonMap(msg?['bodyValues']);
      String? text;
      for (final v in bodyValues.values) {
        final value = jsonMap(v)['value'];
        if (value is String && value.isNotEmpty) {
          text = value;
          break;
        }
      }
      if (mounted) {
        setState(() {
          _message = msg;
          _body = text ?? (msg?['preview'] as String?) ?? body;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _body = 'Failed to load: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _message;
    if (m == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final from = firstAddress(m['from']);
    return SingleChildScrollView(
      key: const Key('message-detail'),
      padding: const EdgeInsets.all(Sentin8Spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text((m['subject'] as String?) ?? '(no subject)',
              style: Sentin8Text.headlineMedium),
          const SizedBox(height: Sentin8Spacing.sm),
          Row(
            children: [
              const CircleAvatar(child: Icon(Icons.person)),
              const SizedBox(width: Sentin8Spacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((from['email'] as String?) ?? '',
                        style: Sentin8Text.bodyMedium),
                    Text(_fmt(m['receivedAt'] as String?),
                        style: Sentin8Text.labelSmall),
                  ],
                ),
              ),
            ],
          ),
          const Divider(),
          // SelectionArea keeps the body selectable/copyable while the child
          // stays a plain Text - SelectableText alone exposes no text
          // semantics node, so the body was invisible to screen readers (and
          // to anything reading the semantics tree).
          SelectionArea(
            key: const Key('message-body'),
            child: Text(_body ?? '', style: Sentin8Text.bodyMedium),
          ),
        ],
      ),
    );
  }

  String _fmt(String? iso) {
    if (iso == null) return '';
    try {
      return DateTime.parse(iso).toLocal().toString();
    } catch (_) {
      return '';
    }
  }
}