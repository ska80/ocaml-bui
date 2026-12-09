open Bui
module S = Text_selection
module V = Value
module W = Widget

type model = { text : string; selection : S.t }

type edit = Select_first_line | Replace_selection

type message =
  | Text of string
  | Selection of S.t
  | Request of edit
  | Apply of edit

let initial =
  {
    text = "Café notes\nSelect text with the mouse or Shift and an arrow key.\n";
    selection = S.cursor 0;
  }

let update post model = function
  | Text text -> App.Continue { model with text }
  | Selection selection -> App.Continue { model with selection }
  | Request edit ->
      (* Wait until native text and selection messages have both arrived. *)
      post (Apply edit);
      App.Continue model
  | Apply Select_first_line ->
      let last =
        Option.value
          (String.index_opt model.text '\n')
          ~default:(String.length model.text)
      in
      App.Continue { model with selection = S.make ~anchor:0 ~caret:last }
  | Apply Replace_selection ->
      let text, selection =
        S.replace ~text:model.text ~selection:model.selection "✓"
      in
      App.Continue { text; selection }

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.const "F5: select first line. F6: replace the selection with ✓.");
      W.text_area ~rows:6
        ~value:(V.from_model (fun m -> m.text))
        ~on_change:(fun text -> Text text)
        ~selection:(V.from_model (fun m -> m.selection))
        ~on_selection_change:(fun selection -> Selection selection)
        ();
      W.label
        (V.from_model (fun m ->
             Printf.sprintf "Anchor: %d bytes. Caret: %d bytes."
               (S.anchor m.selection) (S.caret m.selection)));
    ]

let () =
  let inbox = ref None in
  let on_ready session_inbox = inbox := Some session_inbox in
  let post message =
    Option.iter (fun inbox -> ignore (App.Inbox.post inbox message)) !inbox
  in
  let shortcuts =
    [
      (Shortcut.make (Function 5), Request Select_first_line);
      (Shortcut.make (Function 6), Request Replace_selection);
    ]
  in
  App.run ~title:"BUI text selection" ~width:460 ~height:210 ~init:initial
    ~shortcuts ~on_ready ~update:(update post) view
