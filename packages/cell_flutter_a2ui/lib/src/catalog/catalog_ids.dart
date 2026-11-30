// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Stable id advertised to agents. Do not change without a major bump.
///
/// This string is part of the protocol surface. It is not derived from
/// the package version, so a version bump does not force agents to
/// re-learn the id.
const String kMitosisCatalogId =
    'https://opencell.dev/catalogs/mitosis/v1/catalog.json';
