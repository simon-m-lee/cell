// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The RESTful transport adapter for the external communication boundary.
///
/// This library provides the physical infrastructure required to bridge
/// standard HTTP/HTTPS protocols with the internal framework boundary.
/// It allows external clients to interact with the reactive graph using
/// standard web conventions.
///
/// ### Environmental Constraints
/// This library depends on `dart:io`. Because it binds to physical network
/// sockets via the Dart VM, it is separated from the core `cell_skin`
/// package. This ensures that web-based applications or Flutter Web
/// projects can compile the core library without inheriting an
/// incompatible `dart:io` dependency.
///
/// ### How it works
/// When an HTTP request arrives at the adapter:
/// 1. **Request Ingress**: The [RestAdapter] intercepts the HTTP request
///    and extracts the body and parameters.
/// 2. **Identity Verification**: The [SkinAuth] component extracts
///    authentication markers (such as headers or bearer tokens) to
///    identify the caller.
/// 3. **Internal Dispatch**: The request is converted into an internal
///    message and dispatched into the graph for processing.
/// 4. **Response Egress**: The result of the operation is serialized
///    into its JSON representation and returned as a standard REST response.
///
/// ### Usage
/// ```dart
/// import 'package:cell_skin/cell_skin.dart';
/// import 'package:cell_skin/cell_skin_rest.dart';
///
/// // Bind the communication boundary to a network port
/// final adapter = await RestAdapter.bind(
///   membrane: membrane,
///   auth: const AllowAllSkinAuth(), // Define the identity provider
/// );
/// ```
///
/// ### Reliability and Integrity
/// The adapter ensures that protocol-level failures (such as 401 Unauthorized
/// or 404 Not Found) are correctly mapped to internal [WireError] types.
/// This ensures that the system's persistent audit log remains the
/// authoritative source of truth for successful state changes, while
/// transport-level issues are handled at the boundary.
///
/// ### See also
/// - [RestAdapter]: The HTTP server implementation.
/// - [SkinMembrane]: The boundary layer this library exposes.
/// - [SkinAuth]: The mechanism used to verify identity during requests.
///
/// {@category Features}
/// {@category Networking}
library;

export 'src/adapters/rest/rest_adapter.dart';
export 'src/adapters/rest/skin_request_log.dart';
export 'src/security/skin_auth.dart';
export 'src/security/context_bridge.dart';
