open Bui
module W = Widget
module V = Value

type page = Profile | Display

type state = {
  page : page;
  name : string;
  theme : Theme.t;
  font_size : float;
  show_grid : bool;
  opacity : float;
}

type message =
  | Choose of page
  | Name of string
  | Set_theme of Theme.t
  | Font_size of float
  | Grid of bool
  | Opacity of float
  | Close

let init =
  {
    page = Profile;
    name = "";
    theme = Theme.Dark;
    font_size = 11.;
    show_grid = true;
    opacity = 0.8;
  }

let update model = function
  | Choose page -> App.Continue { model with page }
  | Name name -> App.Continue { model with name }
  | Set_theme theme -> App.Continue { model with theme }
  | Font_size font_size -> App.Continue { model with font_size }
  | Grid show_grid -> App.Continue { model with show_grid }
  | Opacity opacity -> App.Continue { model with opacity }
  | Close -> App.Quit

let profile =
  W.column ~padding:10 ~spacing:8
    [
      W.label (V.const "Display name");
      W.text_input ~placeholder:"Name"
        ~value:(V.from_model (fun m -> m.name))
        ~on_change:(fun name -> Name name)
        ();
    ]

let display =
  W.column ~padding:10 ~spacing:8
    [
      W.segmented ~label:"Theme" ~equal:( = )
        ~choices:[ (Theme.Dark, "Dark"); (Theme.Light, "Light") ]
        ~value:(V.from_model (fun m -> m.theme))
        ~on_change:(fun theme -> Set_theme theme)
        ();
      W.segmented ~label:"Text size" ~equal:Float.equal
        ~choices:[ (9., "9 pt"); (11., "11 pt"); (14., "14 pt") ]
        ~value:(V.from_model (fun m -> m.font_size))
        ~on_change:(fun points -> Font_size points)
        ();
      W.checkbox ~label:"Show grid"
        ~value:(V.from_model (fun m -> m.show_grid))
        ~on_change:(fun checked -> Grid checked)
        ();
      W.slider ~label:"Opacity" ~min:0. ~max:1.
        ~value:(V.from_model (fun m -> m.opacity))
        ~on_change:(fun opacity -> Opacity opacity)
        ();
    ]

module Pages : Element with type model = state and type msg = message = struct
  type model = state

  type msg = message

  let spec =
    spec
      (W.tabs ~equal:( = )
         ~pages:[ (Profile, "Profile", profile); (Display, "Display", display) ]
         ~selected:(V.from_model (fun m -> m.page))
         ~on_change:(fun page -> Choose page)
         ())
end

let side_pages () =
  let icon name =
    match Icon.of_name name with
    | Some icon -> icon
    | None -> failwith ("Unknown BUI icon: " ^ name)
  in
  W.side_tabs ~equal:( = )
    ~pages:
      [
        (Profile, "Profile", icon "USER", profile);
        (Display, "Display", icon "WINDOW", display);
      ]
    ~selected:(V.from_model (fun m -> m.page))
    ~on_change:(fun page -> Choose page)
    ()

let open_preferences pages =
  let view =
    W.column ~padding:12 ~spacing:8
      [ pages; W.button ~text:"Close" ~on_click:Close () ]
  in
  App.run
    ~theme:(V.from_model (fun m -> m.theme))
    ~font_size:(V.from_model (fun m -> m.font_size))
    ~title:"BUI preferences" ~width:420 ~height:220 ~init ~update view

let () =
  match Array.to_list Sys.argv with
  | [ _ ] -> open_preferences (module Pages)
  | [ _; "--side" ] -> open_preferences (side_pages ())
  | _ ->
      prerr_endline "Usage: preferences [--side]";
      exit 2
