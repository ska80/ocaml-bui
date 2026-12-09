open Bui
module S = Text_selection
module V = Value
module W = Widget

type model = { text : string; selection : S.t; clipboard_status : string }

type edit = Select_first_line | Replace_selection | Copy | Paste

type message =
  | Text of string
  | Selection of S.t
  | Request of edit
  | Apply of edit

let initial =
  {
    text = "Café notes\nSelect text with the mouse or Shift and an arrow key.\n";
    selection = S.cursor 0;
    clipboard_status = "";
  }

let status model clipboard_status = App.Continue { model with clipboard_status }

let first_line_end text =
  Option.value (String.index_opt text '\n') ~default:(String.length text)

let heading_color = Color.rgb ~r:0.72 ~g:0.94 ~b:1.

let heading_background = Color.rgba ~r:0.11 ~g:0.28 ~b:0.36 ~a:0.65

let spans model =
  let last = first_line_end model.text in
  if last = 0 then []
  else
    [
      Text_span.make ~foreground:heading_color ~background:heading_background
        ~first:0 ~last ();
    ]

let update post model = function
  | Text text -> App.Continue { model with text }
  | Selection selection -> App.Continue { model with selection }
  | Request edit ->
      (* Wait until native text and selection messages have both arrived. *)
      post (Apply edit);
      App.Continue model
  | Apply Select_first_line ->
      App.Continue
        {
          model with
          selection = S.make ~anchor:0 ~caret:(first_line_end model.text);
        }
  | Apply Replace_selection ->
      let text, selection =
        S.replace ~text:model.text ~selection:model.selection "✓"
      in
      App.Continue { model with text; selection }
  | Apply Copy -> (
      let first, last = S.range model.selection in
      if first = last then status model "Select text before copying."
      else
        match
          Clipboard.set_text (String.sub model.text first (last - first))
        with
        | Ok () -> status model "Copy requested."
        | Error error -> status model (Clipboard.error_message error))
  | Apply Paste -> (
      match Clipboard.get_text () with
      | Ok "" -> status model "The clipboard returned no text."
      | Ok paste ->
          let text, selection =
            S.replace ~text:model.text ~selection:model.selection paste
          in
          App.Continue
            { text; selection; clipboard_status = "Pasted clipboard text." }
      | Error error -> status model (Clipboard.error_message error))

let view =
  W.column ~padding:12 ~spacing:8
    [
      W.label
        (V.const "F5: select first line. F6: replace the selection with ✓.");
      W.label (V.const "F7: copy the selection. F8: paste clipboard text.");
      W.text_area ~rows:6
        ~value:(V.from_model (fun m -> m.text))
        ~spans:(V.from_model spans)
        ~on_change:(fun text -> Text text)
        ~selection:(V.from_model (fun m -> m.selection))
        ~on_selection_change:(fun selection -> Selection selection)
        ();
      W.label
        (V.from_model (fun m ->
             Printf.sprintf "Anchor: %d bytes. Caret: %d bytes."
               (S.anchor m.selection) (S.caret m.selection)));
      W.label (V.from_model (fun m -> m.clipboard_status));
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
      (Shortcut.make (Function 7), Request Copy);
      (Shortcut.make (Function 8), Request Paste);
    ]
  in
  App.run ~title:"BUI text selection" ~width:460 ~height:280 ~init:initial
    ~shortcuts ~on_ready ~update:(update post) view
