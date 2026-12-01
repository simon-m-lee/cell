# Changelog

## 2.0.0

Stable release alongside `cell_flutter` 2.0.0. Pure re-export shim; the
surface is identical to 2.0.0-beta.2. Deprecation at the library level
remains deliberate — migrate to `package:cell_flutter/cell_flutter.dart`
(+ `devtools.dart`) and drop this package.

## 2.0.0-beta.1

Initial release. Restores the 1.x import shape (main barrel + DevTools
symbols) as a deprecated library for the `cell_flutter` 1.2.0 → 2.0.0
migration window. Dual-import safety is covered by the compat test suite
and the `cell_compat_dual_import` lint rule in `cell_flutter_lints` 1.2.
