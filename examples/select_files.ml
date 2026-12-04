open Bui

let run ?directory ?(folder = false) () =
  let update () result =
    Option.iter (List.iter (Printf.printf "%S\n")) result;
    App.Quit
  in
  let title, view =
    if folder then
      ( "BUI select folder",
        Widget.directory_browser ?directory
          ~on_result:(Option.map (fun path -> [ path ]))
          () )
    else
      ( "BUI select files",
        Widget.file_browser_multiple ?directory ~on_result:Fun.id () )
  in
  App.run ~title ~width:820 ~height:500 ~init:() ~update view

let () =
  match Array.to_list Sys.argv with
  | [ _ ] -> run ()
  | [ _; "--folder" ] -> run ~folder:true ()
  | [ _; "--folder"; directory ] -> run ~folder:true ~directory ()
  | [ _; directory ] -> run ~directory ()
  | _ ->
      prerr_endline "Usage: select_files [--folder] [DIRECTORY]";
      exit 2
