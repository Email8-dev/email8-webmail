// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Email8:Webmail
// SPDX-License-Identifier: Apache-2.0

// URL router - re-exported from sentin8.

import 'package:flutter/foundation.dart';
import 'package:sentin8/sentin8.dart' show navigateTo, currentRoute;

export 'package:sentin8/sentin8.dart' show navigateTo, currentRoute;

/// The route the shell should be rendering.
///
/// [navigateTo] only rewrites the address bar, and it does so with
/// `history.replaceState`, which fires neither `popstate` nor `hashchange`.
/// So a page that navigates on its own (tapping a mailbox row, opening a
/// message) would change the URL while the shell kept rendering the previous
/// route - the user taps INBOX and nothing happens.
///
/// Pages therefore navigate through [openRoute], which updates the URL *and*
/// bumps this notifier; the shell listens and re-renders.
final ValueNotifier<String> routeNotifier = ValueNotifier<String>('/');

/// Navigate from a page: move the address bar and tell the shell.
void openRoute(String route) {
  if (routeNotifier.value != route) {
    routeNotifier.value = route;
  }
  navigateTo(route);
}
