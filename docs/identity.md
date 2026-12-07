# Widget identity

Identity lets the binding tell whether a widget is the same one after an update. In a keyed row or
column, a key is a string that identifies one child. Keys must be unique within their parent.  Two
different parents can use the same key.

`Widget.keyed_column` and `Widget.keyed_row` take a `keys` function and an `item` function.  `keys`
reads the keys in display order from the model. `item` describes a child when its key first
appears. If data for a child changes while its key stays, use `Value.from_model` to read the new
data. Do not use a child's position as its key if it can move.

## Apply a new order

The binding mounts the initial children and reads `keys` again after each batch of messages. A batch
that ends in `Quit` does not change the tree. The binding makes sure that the keys are unique before
it changes that row or column. Duplicate keys raise `Invalid_argument`.

If a key stays in the list, the binding keeps the same native child. If its position changes, the
binding moves it within the same parent without detaching it. This keeps keyboard focus, the active
text edit, and any state that BUI holds for the child. A model change to a property can still affect
that state. For example, disabling a text field ends its edit.

If a key leaves, the binding removes the child and stops reading its model-dependent properties.
BUI clears focus and other input state that refers to that child. If the key returns later, `item`
makes a new child. The old BUI state does not return.

## Keep native and OCaml lifetimes separate

The binding applies changes after BUI returns and the OCaml code reads the last event in the batch.
The binding does not add, move, or remove children inside a C callback. When a child goes away,
the binding forgets its message handlers and clears the native listener records before it frees
the child tree. Event indices are not reused during a session. If a queued event refers to a
handler that is gone, the binding drops it. If a key function or child factory raises an
exception, the session cannot continue.

An unchanged key list does not trigger writes to the native child order. The binding reads only
model-dependent properties for retained children. New children get their initial properties from the
final model of the batch. The binding does not rebuild the root or recreate widgets that only
moved. Each listed child stays mounted even if a scroll view hides it.

Keyed rows and columns can nest. A move keeps the widget in the same parent. The root and all
ordinary containers keep their declared structure. This contract does not yet cover arbitrary
replacement of a widget with a different type.
