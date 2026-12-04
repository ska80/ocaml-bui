open Bui
module W = Widget
module V = Value

type orientation = Landscape | Portrait

type message = Show of orientation | Close

let pattern ~width ~height ~red ~blue =
  let pixels =
    String.init
      (width * height * 4)
      (fun i ->
        let x = i / 4 mod width and y = i / 4 / width in
        let stripe = ((x / 8) + (y / 8)) mod 2 = 0 in
        Char.chr
          (match i mod 4 with
          | 0 -> if stripe then red else red / 2
          | 1 -> 180 * y / (height - 1)
          | 2 -> if stripe then blue else blue / 2
          | _ -> if x < 4 || y < 4 then 128 else 255))
  in
  Image.rgba8 ~width ~height pixels

let landscape = pattern ~width:96 ~height:48 ~red:225 ~blue:75

let portrait = pattern ~width:48 ~height:96 ~red:75 ~blue:225

let selected =
  V.from_model (function
    | Landscape -> landscape
    | Portrait -> portrait)

let preview title fit =
  W.column ~spacing:4
    [ W.label (V.const title); W.image ~fit ~height:128 selected ]

let view : (orientation, message) element =
  W.column ~padding:12 ~spacing:8
    [
      W.row ~spacing:8
        [
          W.button ~text:"Landscape" ~on_click:(Show Landscape) ();
          W.button ~text:"Portrait" ~on_click:(Show Portrait) ();
          W.button ~text:"Close" ~on_click:Close ();
        ];
      W.row ~spacing:8
        [ preview "Contain" Image.Contain; preview "Cover" Image.Cover ];
    ]

let update _ = function
  | Show orientation -> App.Continue orientation
  | Close -> App.Quit

let () =
  App.run ~title:"BUI image preview" ~width:420 ~height:220 ~init:Landscape
    ~update view
