# HowTo-CellForm.md — multi-cell forms with `CellFormController`

`CellFormController` (2.0.0) federates several `ValueCell`s into one form:
a validation pipeline, dirty tracking, and a submission gate. It is a
plain Dart class over core cells — it does **not** replace Flutter's
`Form` / `FormField`; it binds cell state to them. Runnable versions of
every example below live in `test/forms/cell_form_examples_test.dart`.

## 1. Simple form (sync validation)

```dart
final name = Cell.state<String>(initial: '');
final email = Cell.state<String>(initial: '');

final form = CellFormController()
  ..aggregate('name', name.cell,
      validator: (v) => (v?.isEmpty ?? true) ? 'Name required' : null)
  ..aggregate('email', email.cell,
      validator: (v) => (v?.contains('@') ?? false) ? null : 'Bad email');

// In the widget tree, bind the fields and observe the gate:
Column(children: [
  CellTextField(cell: name.cell),
  CellTextField(cell: email.cell),
  CellValueBuilder<bool>(
    cell: form.isValid,
    builder: (_, valid) => Text('valid:${valid ?? false}'),
  ),
  TextButton(
    onPressed: () async {
      final result = await form.submit(onValid: save);
      if (!result.isSuccess) print(result.fieldErrors);
    },
    child: const Text('Save'),
  ),
])
```

Sync validators run in registration order. The first non-null message
wins per field.

## 2. Async validation (username availability)

```dart
final username = Cell.state<String>(initial: '');
final form = CellFormController()
  ..aggregate('username', username.cell, asyncValidator: (v) async {
    final value = v ?? '';
    if (value.isEmpty) return 'Username required';
    if (await api.usernameTaken(value)) return 'Username taken';
    return null;
  });
```

Async validators run only after the sync stage passes. Each run is
tagged with a generation counter: if the field's value changes while the
future is in flight (or a newer `validate()` starts), the stale result is
discarded. Dart futures cannot be cancelled — the discard is the
cancellation.

## 3. Nested `CellScope` forms

Each scope holds its own controller; registrations never cross scope
boundaries:

```dart
CellScope(
  cells: {#outer: outerName.cell},
  child: CellScope(
    cells: {#inner: innerName.cell},
    child: Column(children: [
      CellTextField(cell: outerName.cell),
      CellTextField(cell: innerName.cell),
    ]),
  ),
)
```

## 4. Binding via `CellFormField`

`CellFormField` gains optional `controller:` / `name:` parameters. The
field registers its cell (merge semantics — caller validators configured
through `aggregate` are kept) and renders the controller's error channel
as the `FormField` error text:

```dart
CellFormField<String>(
  cell: value.cell,
  controller: form,
  name: 'field',
  builder: (state) => TextField(
    onChanged: state.didChange,
    decoration: InputDecoration(errorText: state.errorText),
  ),
)
```

## Error channels

Each field has an error cell (`form.errorCellOf('field')`) that emits
`type: 'error'` pulses carrying the message when invalid and `null` data
pulses when valid — the same unified taxonomy as the async operators, so
`CellAsyncBuilder` renders it uniformly.

## See also

- `doc/rfc/RFC-004.md` — the normative API contract.
- `HowTo-Forms.md` — the 1.x field-binding surface.
- `test/forms/` — the full test matrix (sync, async, cancel, dirty,
  submission gate, nested scopes, examples).
