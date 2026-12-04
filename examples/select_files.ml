open Bui

let run ?directory () =
  let update () result =
    Option.iter (List.iter (Printf.printf "%S\n")) result;
    App.Quit
  in
  App.run ~title:"BUI select files" ~width:820 ~height:500 ~init:() ~update
    (Widget.file_browser_multiple ?directory ~on_result:Fun.id ())

let () =
  match Array.to_list Sys.argv with
  | [ _ ] -> run ()
  | [ _; directory ] -> run ~directory ()
  | _ ->
      prerr_endline "Usage: select_files [DIRECTORY]";
      exit 2
