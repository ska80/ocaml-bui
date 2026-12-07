open Bui
module W = Widget
module V = Value
module Titles = Map.Make (String)

type state = {
  order : string list;
  titles : string Titles.t;
  next : int;
  query : string;
}

type message =
  | Add
  | Reverse
  | Filter of string
  | Edit of string * string
  | Remove of string
  | Close

let initial =
  {
    order = [ "1"; "2" ];
    titles =
      Titles.empty
      |> Titles.add "1" "Draft the outline"
      |> Titles.add "2" "Send for review";
    next = 3;
    query = "";
  }

let update model = function
  | Add ->
      let key = string_of_int model.next in
      App.Continue
        {
          order = key :: model.order;
          titles = Titles.add key "" model.titles;
          next = model.next + 1;
          query = "";
        }
  | Reverse -> App.Continue { model with order = List.rev model.order }
  | Filter query -> App.Continue { model with query }
  | Edit (key, title) ->
      App.Continue { model with titles = Titles.add key title model.titles }
  | Remove key ->
      App.Continue
        {
          model with
          order =
            List.filter
              (fun existing -> not (String.equal key existing))
              model.order;
          titles = Titles.remove key model.titles;
        }
  | Close -> App.Quit

let visible_keys m =
  if m.query = "" then m.order
  else
    let prefix = String.lowercase_ascii m.query in
    List.filter
      (fun key ->
        let title = String.lowercase_ascii (Titles.find key m.titles) in
        String.starts_with ~prefix title)
      m.order

let compact child = W.row_weight (V.const 0) child

let task key =
  W.row ~spacing:8
    [
      W.text_input ~placeholder:"New task"
        ~value:(V.from_model (fun m -> Titles.find key m.titles))
        ~on_change:(fun title -> Edit (key, title))
        ();
      compact (W.button ~text:"Remove" ~on_click:(Remove key) ());
    ]

module Tasks : Element with type model = state and type msg = message = struct
  type model = state

  type msg = message

  let spec =
    spec
      (W.scroll ~height_units:9
         (W.keyed_column ~spacing:4 ~keys:visible_keys ~item:task ()))
end

let filter_keys m = if m.query = "" then [ "query" ] else [ "query"; "clear" ]

let filter_item = function
  | "query" ->
      W.search_input ~placeholder:"Filter by title"
        ~value:(V.from_model (fun m -> m.query))
        ~on_change:(fun query -> Filter query)
        ()
  | "clear" -> compact (W.button ~text:"Clear filter" ~on_click:(Filter "") ())
  | _ -> assert false

let view : (state, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.row ~spacing:8
        [
          W.button ~text:"Add task" ~on_click:Add ();
          W.button ~text:"Reverse" ~on_click:Reverse ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
      W.keyed_row ~spacing:8 ~keys:filter_keys ~item:filter_item ();
      (module Tasks);
    ]

let () =
  App.run ~title:"BUI tasks" ~width:520 ~height:280 ~init:initial ~update view
