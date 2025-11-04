
open WebFramework;;
open WebCore;;

(*
* -------------------------------------------------------------------
* WebMain (our web application's main entry point)
* -------------------------------------------------------------------
* This item is less defined, but the idea is that this is our main 
* entry point. It is a functor which allows us to abstact over the 
* actual implementation of the components. 
*)

module WebMain (B : WEB_DISPATCHER) =
    struct
        let dispatch req = 
            match (Request.get_path_as_list req) with 
                (* handle requests to the blog *)
                | "blog"::_ -> B.dispatch req
                (* handle requests for static files *)                
                | _         -> StaticFiles.dispatch req
    end;;

(*
* -------------------------------------------------------------------
* Blog (a sample application)
* -------------------------------------------------------------------
* This needs to define at least 1 function, the dispatcher. The 
* dispatcher will provide a mapping between the deconstructed 
* path and a response. 
*
* There is also a stub controller, which gets dispatched to and 
* returns a response based on the values passed. 
*)

module Blog =
struct

    module Database =
    struct 
        
        type date  = Date of int * int * int;;
        type entry = Entry of string * string * date;;
        
        let db = ref ([] : (int * entry) list);;
        
        let init_db = function () ->
            if (Sys.file_exists "blog.db") then
                begin 
                    let input = open_in_bin "blog.db" in
                    db := (Marshal.from_channel input : (int * entry) list);
                    close_in input;     
                    ()
                end
            else 
                ()
        
        let insert_entry e = 
            let next_id = (List.length (!db) + 1) in
            db := [ (next_id, e) ] @ (!db); 
            let out = open_out_bin "blog.db" in
            Marshal.to_channel out (!db) [];
            close_out out;
            ()
        
        let find_entry_by_id id = 
            try 
                Some(List.assoc id (!db))
            with 
                _ -> None
            
    end;;
    
    let build_page title header =
        Format.sprintf 
            "<html>
             <head>
                <title>%s</title>
             </head>
             <body>
             <h1>Bloggin'</h1>
             <hr>
             <a href='/blog'>home</a> | <a href='/blog/create'>create</a>
             <hr>
             %s
             </body>"
            title header
    
    let handle_error =
        Response.create 
            200 
            (build_page "An Error has occured" "An error has occurred")
    
    let create =
        Response.create 
            200
            (build_page "Create Blog Entry" 
            "<form action='/blog/save_new'>
            Year:  <input type='text' name='year' size='4'>
            Month: <input type='text' name='month' size='2'>
            Day:   <input type='text' name='day' size='2'>                        
            <hr>
            Title:  <input type='text' name='title'><br>      
            Body:  <input type='text' name='body'><br>                  
            <hr>
            <input type='submit'>      
            </form>")    
    
    let save_new req =
        let body  = Request.get_param_for req ~key:"body"  in
        let title = Request.get_param_for req ~key:"title" in        
        let year  = Request.get_param_for req ~key:"year"  in
        let month = Request.get_param_for req ~key:"month" in
        let day   = Request.get_param_for req ~key:"day"   in                    
        try 
            let date  = Database.Date((int_of_string year), (int_of_string month), (int_of_string day)) in
            (Database.insert_entry (Database.Entry(title, body, date)));
            Response.create 
                200
                (build_page "Save new entry" "Thank you for submitting your entry.")
        with
            _ -> handle_error
    
    let view req id = 
        Response.create 
            200
            (build_page "View Entry" 
             (match (Database.find_entry_by_id (int_of_string id)) with 
                    | None    -> ("No entry found for " ^ id)
                    | Some(x) -> (ExtLib.dump(x))))
    
    let index req =
        Response.create 
            200
            (build_page 
                "Blog Index" 
                (String.concat 
                    "<br>" 
                    (List.map 
                        (fun (id, Database.Entry(title,_,Database.Date(y,m,d))) ->
                            ("<a href='/blog/view/" ^ (string_of_int id) ^ "'>" 
                             ^ title ^ " - " ^ (string_of_int y) ^ "/" ^ (string_of_int m) ^ "/" ^ (string_of_int d) 
                             ^ "</a>"))    
                     (!Database.db))))        

    let dispatch req = 
        match (Request.get_path_as_list req) with
            | ["blog"]
                -> (index req)

            | "blog"::"create"::[]
                -> (create)
                
            | "blog"::"save_new"::[]
                -> (save_new req)      
                
            | "blog"::"view"::id::[]
                -> (view req id)                                         

            | _ -> Response.create 
                        404 
                        ("No Blog Action Found for " 
                         ^ (Request.get_full_path_as_string req))

end;;

(* Create a new server with our WebMain and Blog modules *)
module MyBlog    = (Blog : WEB_DISPATCHER);;
module MyWebMain = (WebMain(MyBlog) : WEB_DISPATCHER);;
module MyHTTP_Daemon = HTTP_Daemon(MyWebMain);;
(* Now start a server *)
let d = MyHTTP_Daemon.new_daemon () in
    Blog.Database.init_db ();
    MyHTTP_Daemon.run d;
;;



