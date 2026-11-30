// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:flutter/material.dart';

/// Inline error shown when a Mitosis component's registry lookup fails.
///
/// Not a catalog component: builders render it when a `cellId` is missing
/// or has the wrong type, so a binding failure never escapes the build.
class CellBindingError extends StatelessWidget {
  /// Creates an error line for [component] and [id] with [message].
  const CellBindingError({
    super.key,
    required this.component,
    required this.id,
    required this.message,
  });

  /// The component name that failed, such as `CellValue`.
  final String component;

  /// The `cellId` that failed to resolve.
  final String id;

  /// The failure reason, such as `no cell`.
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Text(
      '$component: $message "$id"',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.error,
      ),
    );
  }
}
