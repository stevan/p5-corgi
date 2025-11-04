```ocaml
module type LOGGER = 
    sig 
        type log_level
        class logger : 
            object 
                method log : log_level -> string -> unit 
            end 
    end;;

module Logger : LOGGER = 
    struct
        type log_level = Debug | Warn
        class logger =
            object (self)
                method log level message = 
                    (* ignore level here for brevity *)
                    print_string (message)
                    ()
            end
    end;;

module DatabaseLogger : LOGGER = 
    struct
        type log_level = Debug | Warn
        class logger dbh table_name =
            object (self)
                method log level message = 
                    (* made up syntax here, but you get the idea *)
                    dbh.do("INSERT INTO " 
                            ^ table_name 
                            ^ " SET " 
                            ^ "message = '" ^ message ^ "'"
                            (* ignoreing the fact that this 
                               wont stringify automagically *)
                            ^ "level = '" ^ level ^ "'");
                    ()
            end
    end;;    

(* now make our application functor *)
module Application (L : LOGGER) = 
    struct
        (* ... stuff here ... *)
        class app =
            object (self) 
                method log_message (level : L.log_level) message =
                    L.log(level message)
            end
    end;;
    
module MyApplication = Application(Logger);;   
    
module MyDatabaseApplication = Application(DatabaseLogger);;   

let db_app = new MyDatabaseApplication.app in 
    ...
;;

let app = new MyApplication.app in 
    ...
;;

```
