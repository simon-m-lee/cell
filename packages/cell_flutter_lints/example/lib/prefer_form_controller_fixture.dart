// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// expect_lint fixtures for cell_prefer_form_controller.
// ignore_for_file: unused_field, unused_element

import 'package:cell_flutter/cell_flutter.dart';

// expect_lint: cell_prefer_form_controller
class HandRolledForm {
  final ValueCell<String> name = Cell.state<String>(initial: '').cell;
  final ValueCell<String> email = Cell.state<String>(initial: '').cell;
  final ValueCell<String> city = Cell.state<String>(initial: '').cell;

  void validate() {}
  void submit() {}
}

// NOT a lint: the controller is present.
class FederatedForm {
  final ValueCell<String> name = Cell.state<String>(initial: '').cell;
  final ValueCell<String> email = Cell.state<String>(initial: '').cell;
  final ValueCell<String> city = Cell.state<String>(initial: '').cell;
  final CellFormController controller = CellFormController();

  void validate() {}
  void submit() {}
}

// NOT a lint: only two cells.
class SmallForm {
  final ValueCell<String> name = Cell.state<String>(initial: '').cell;
  final ValueCell<String> email = Cell.state<String>(initial: '').cell;

  void submit() {}
}
