module C = Configurator.V1

let () =
  C.main ~name:"bui" (fun c ->
    let pc =
      match C.Pkg_config.get c with
      | Some pc -> pc
      | None -> C.die "Install pkg-config to find the BUI C kit."
    in
    match C.Pkg_config.query_expr_err pc ~package:"bui-kit" ~expr:"bui-kit = 0.6.0" with
    | Ok { cflags; libs } ->
        C.Flags.write_sexp "c_flags.sexp" cflags;
        C.Flags.write_sexp "c_library_flags.sexp" libs
    | Error error ->
        C.die "Build BUI v0.6.0 and set PKG_CONFIG_PATH as shown in docs/build.md.\n%s" error)
