# Widget identity

Identity lets the binding tell whether a widget is the same one after an update. In a keyed layout,
a key is a string that identifies one child. Keys must be unique within their parent.  Two different
parents can use the same key.

`Widget.keyed_column`, `Widget.keyed_row`, and `Widget.keyed_grid` take a `keys` function and an
`item` function. `keys` reads the keys in display order from the model. `item` describes a child
when its key first appears. If data for a child changes while its key stays, use `Value.from_model`
to read the new data. Do not use a child's position as its key if it can move.

## Apply a new order

The binding mounts the initial children and reads `keys` again after each batch of messages. A batch
that ends in `Quit` does not change the tree. The binding makes sure that the keys are unique before
it changes the layout. Duplicate keys raise `Invalid_argument`.

If a key stays in the list, the binding keeps the same native child. If its position changes, the
binding moves it within the same parent without detaching it. This keeps keyboard focus, the active
text edit, and any state that BUI holds for the child. A model change to a property can still affect
that state. For example, disabling a text field ends its edit.

If a key leaves, the binding removes the child and stops reading its model-dependent properties.
BUI clears focus and other input state for that child. Removing a list or tree discards any
unfinished rename. If the user submits a rename in the same batch as a posted removal, `update`
receives the rename first.

If the key returns later, `item` makes a new child. The old BUI state does not return.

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

Keyed layouts can nest. A move keeps the widget in the same parent. The root and all ordinary
containers keep their declared structure. This contract does not yet cover arbitrary replacement of
a widget with a different type.

## Keys for list rows and grid tiles

`Widget.keyed_list_view` and `Widget.keyed_grid_view` use keys for data within one widget. The keys
do not identify separate child widgets. Reordering keeps a surviving selection, but clears native
selection undo. It also cancels an unfinished list rename. See [keyed list
rows](widgets.md#keyed-list-rows) and [keyed grid tiles](widgets.md#keyed-grid-tiles) for the model
and input rules.
