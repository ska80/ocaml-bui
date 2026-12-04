open Bui

type mode = Files | Folder | Save

let run ?directory mode =
  let update () result =
    Option.iter (List.iter (Printf.printf "%S\n")) result;
    App.Quit
  in
  let single result = Option.map (fun path -> [ path ]) result in
  let title, view =
    match mode with
    | Files ->
        ( "BUI select files",
          Widget.file_browser_multiple ?directory ~on_result:Fun.id () )
    | Folder ->
        ( "BUI select folder",
          Widget.directory_browser ?directory ~on_result:single () )
    | Save ->
        ( "BUI choose save path",
          Widget.save_file_browser ?directory ~suggested_name:"untitled.txt"
            ~on_result:single () )
  in
  App.run ~title ~width:820 ~height:500 ~init:() ~update view

let () =
  match Array.to_list Sys.argv with
  | [ _ ] -> run Files
  | [ _; "--folder" ] -> run Folder
  | [ _; "--folder"; directory ] -> run ~directory Folder
  | [ _; "--save" ] -> run Save
  | [ _; "--save"; directory ] -> run ~directory Save
  | [ _; directory ] -> run ~directory Files
  | _ ->
      prerr_endline "Usage: select_files [--folder | --save] [DIRECTORY]";
      exit 2
