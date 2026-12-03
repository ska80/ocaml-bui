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
| `progress` | A fraction between `0.` and `1.` | `progress` |

`column`, `row`, and `box` take optional `~padding` and `~spacing`. Padding is the space inside a
container around its children. Spacing is the gap between children. Both use integer pixels from 0
to 4096. Omit them for BUI defaults. BUI calculates the sizes of child widgets.

Use UTF-8 for text. Do not put a NUL byte (`'\000'`) inside a string. An invalid parameter raises
`Invalid_argument` at construction or when the binding reads it. A slider requires finite limits
with `min < max` and a finite difference. An initial or model value outside those limits raises
`Invalid_argument`.

The optional `~enabled` parameter takes a `bool` value description. The default is `Value.const
true`. Pass `Value.from_model` to change it when the model changes. Native input sends a button
message on `BK_EV_CLICK` and sends checkbox and slider messages on `BK_EV_CHANGE`. Programmatic
writes from the model use silent setters, which do not send either event.

If an editable value uses `Value.const`, BUI keeps the edited value. If it uses `Value.from_model`,
the model controls the value. When an update returns the old model, the binding restores the old
value if input changed it. Use the value from `on_change` to accept the edit.
