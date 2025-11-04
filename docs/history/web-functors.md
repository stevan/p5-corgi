

```ocaml
open WebCore;;

(* basic module interface *)

module type WEB_DISPATCHER =
sig
    val dispatch : Request.t -> Response.t
end;;
    
(* A simple WEB_DISPATCHER to server static files *)

module StaticFiles =
    struct
        let dispatch req = 
            let file_path = (Request.get_path_as_string req) in
            if (Sys.file_exists file_path) then
                Response.create 
                    ~headers:[("Content-type", "text/html")]
                    200
                    (ExtLib.input_file file_path)
            else 
                Response.create 
                    ~headers:[("Content-type", "text/html")]
                    404 
                    ("<html><head><title>404 File Not Found</title></head>" 
                     ^ "<body><h1>File Not Found</h1><hr>" 
                     ^ file_path
                     ^ "</body></html>")
    end;;    
    
    
(* A simple HTTP_daemon based server for WEB_DISPATCHER *)

module HTTP_Daemon (D : WEB_DISPATCHER) =
struct

    let handler req = 
        (D.dispatch (Request.create req#path req#params))

    let new_daemon ?(port = 8080) ?(addr = "127.0.0.1") () = 
        new Http_daemon.daemon ~addr ~port ()

    let run d =
        while true do
            let conn = d#accept in
            match conn#getRequest with
                | None     -> () 
                | Some req -> let r = (handler req) in
                                  (conn#respond_with 
                                      (new Http_response.response 
                                             ~code:(Response.get_code r)
                                          ~headers:(Response.get_headers r)
                                             ~body:(Response.get_body r)
                                                 ()));
            conn#close
        done

end;;
```
