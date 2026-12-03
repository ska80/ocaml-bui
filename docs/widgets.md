# Widget specification

`Bui.Widget` constructors return elements with no live C handles. Each constructor accepts only the
parameters for its widget. See [`bui.mli`](../lib/bui.mli) for the full signatures.

| Constructor | Parameters | Native kit node |
| --- | --- | --- |
| `column` | Children in top-to-bottom order | `column` |
| `row` | Children in left-to-right order | `row` |
| `box` | Children in a column with a background and border | `box` |
| `label` | A string `Value.t` | `label` |
| `separator` | No parameters apart from `()` | `separator` |
| `button` | Text, a message to send on click, and optional enabled state | `button` |
| `checkbox` | Label, `bool` value, `bool`-to-message function, and optional enabled state | `checkbox` |
| `slider` | Label, limits, `float` value, `float`-to-message function, and optional enabled state | `slider` |
| `text_input` | Text value and edit handler, plus optional placeholder, submit handler, and enabled state | `text` |
| `dropdown` | Label, fixed choices, equality function, selected value, change message, and optional enabled state | `dropdown` |
| `progress` | A fraction between `0.` and `1.` | `progress` |

`column`, `row`, and `box` take optional `~padding` and `~spacing`. Padding is the space inside a
container around its children. Spacing is the gap between children. Both use integer pixels from 0
to 4096. Omit them for BUI defaults. BUI calculates the sizes of child widgets.

Use UTF-8 for text. Do not put a NUL byte (`'\000'`) inside a string. An invalid parameter raises
`Invalid_argument` at construction or when the binding reads it. A slider requires finite limits
with `min < max` and a finite difference. An initial or model value outside those limits raises
`Invalid_argument`.

The optional `~enabled` parameter takes a `bool` value description. The default is `Value.const
true`. Pass `Value.from_model` to change it when the model changes. BUI sends `BK_EV_CLICK` for
buttons and `BK_EV_CHANGE` for changes to editable values. Writes from the model do not send either
event.

If an editable value uses `Value.const`, BUI keeps the edited value. If it uses `Value.from_model`,
the model controls the value. When an update returns the old model, the binding restores the old
value if input changed it. Use the value from `on_change` to accept the edit.

## Text input

`text_input` edits one line. Use valid UTF-8 with no NUL bytes or line breaks for the value and
placeholder. A placeholder is a hint that BUI shows when the field is empty. `on_change` receives
the entire line after each change, not just the inserted or removed text.

The optional `on_submit` receives the line when the user presses Enter (`BK_EV_SUBMIT`). It runs
even when the line did not change. Escape ends editing without a submit and keeps the edits.  When
the model replaces the line during an edit, the binding moves the caret to the end. The caret marks
where BUI inserts the next character. Accepting the native value does not move it.

## Dropdowns

A dropdown shows a menu of choices. Pass `~choices` as a nonempty list of `(value, label)` pairs.
Use `~equal` to tell the binding when two values are the same. The equality function must not change
state. Each value and each display label must be distinct. A display label cannot be empty.  BUI
uses `"-"` as a menu separator, so you cannot use it as a choice label.

Use the same OCaml type for the selected value and the choices. The selected value must match a
choice under `equal`. The binding sends the selected OCaml value to `on_change`, not its position in
the menu. If the user picks the current choice again, BUI does not send a change message.
