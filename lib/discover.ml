module C = Configurator.V1

let write_flags cflags libs =
  C.Flags.write_sexp "c_flags.sexp" cflags;
  C.Flags.write_sexp "c_library_flags.sexp" libs

let checkout_kit () =
  (* Dune actions run in the build tree or a sandbox, not the source tree. *)
  match Sys.getenv_opt "DUNE_SOURCEROOT" with
  | None | Some "" -> None
  | Some root ->
      let prefix = Filename.concat root ".bui/prefix" in
      let include_dir = Filename.concat prefix "include" in
      let lib_dir = Filename.concat prefix "lib" in
      let headers = [ "BUI_kit.h"; "GPU_raster.h"; "GPU_backend_sink.h" ] in
      if
        List.for_all
          (fun header -> Sys.file_exists (Filename.concat include_dir header))
          headers
        && Sys.file_exists (Filename.concat lib_dir "libbui_kit.so")
      then
        Some
          ( [ "-I" ^ include_dir ],
            [ "-L" ^ lib_dir; "-lbui_kit"; "-Wl,-rpath," ^ lib_dir ] )
      else None

let installed_kit c =
  let pc =
    match C.Pkg_config.get c with
    | Some pc -> pc
    | None ->
        C.die "Install pkg-config to find a separately installed BUI C kit."
  in
  match
    C.Pkg_config.query_expr_err pc ~package:"bui-kit" ~expr:"bui-kit = 0.6.0"
  with
  | Ok { cflags; libs } -> write_flags cflags libs
  | Error error ->
      C.die
        "BUI v0.6.0 was not found. Run ./scripts/build-bui.sh from the \
         repository root, or set PKG_CONFIG_PATH for a separate installation. \
         See docs/build.md.\n\
         %s"
        error

let () =
  C.main ~name:"bui" (fun c ->
      match checkout_kit () with
      | Some (cflags, libs) -> write_flags cflags libs
      | None -> installed_kit c)
