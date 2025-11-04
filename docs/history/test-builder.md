```sml
(* -- general datatypes -- *)

datatype TestStatus = Ok | NotOk;

fun TestStatusToString Ok    = "ok"
  | TestStatusToString NotOk = "not ok";
  
datatype TestDirectiveTag = Todo | Skip | None;

fun TestDirectiveTagToString Todo = "TODO"
  | TestDirectiveTagToString Skip = "SKIP"
  | TestDirectiveTagToString None = "";
   
(* -- emitter -- *)

signature TAP_EMITTER = sig
    val emitPlan        : int -> string
    val emitDiagnostics : string -> string
    val emitTestCase    : TestStatus * int * string * (TestDirectiveTag * string) -> string
end;

structure TAPStringEmitter : TAP_EMITTER = struct

    fun emitPlan (test_count : int) : string = 
        "1.." ^ Int.toString test_count ^ "\n";

    fun emitDiagnostics (lines : string) : string = 
        String.concat(
            map (fn line => "# " ^ line ^ "\n") 
                (String.tokens (fn c => c = #"\n") lines));

    fun emitTestStatus (status : TestStatus) : string = 
        TestStatusToString status;

    fun emitTestNumber (number : int) : string =
        Int.toString number

    fun emitTestDescription (description : string) : string = 
        " - " ^ description;
        
    fun emitTestDirective (None, _)     = ""
      | emitTestDirective (tag, reason) = 
        " # " ^ TestDirectiveTagToString(tag) ^ " " ^ reason;

    fun emitTestCase (status      : TestStatus, 
                      number      : int, 
                      description : string,
                      directive   : (TestDirectiveTag * string)) : string = 
        emitTestStatus(status) 
        ^ " " 
        ^ emitTestNumber(number)
        ^ emitTestDescription(description)    
        ^ emitTestDirective(directive)
        ^ "\n";

end;

(* -- TAP document builder -- *)

functor TAPDocumentBuilder (E : TAP_EMITTER) = struct

    datatype TAPDocumentNode = TestCaseNode of TestStatus                  *
                                               int                         *
                                               string                      *
                                               (TestDirectiveTag * string) * 
                                               string
                             | DiagnosticNode of string;

    datatype TAPDocument = Planned of int * TAPDocumentNode list
                         | NoPlan  of       TAPDocumentNode list;

    fun nodeToString (DiagnosticNode(lines)) = 
            E.emitDiagnostics(lines)
      | nodeToString (TestCaseNode(status, 
                                   number, 
                                   description,
                                   (tag, reason),
                                   lines)) =
            E.emitTestCase(status, number, description, (tag, reason)) 
            ^ E.emitDiagnostics(lines);

    fun countTestNodes ([],                    acc) = acc
      | countTestNodes (TestCaseNode(x)::xs,   acc) = countTestNodes(xs, acc + 1) 
      | countTestNodes (DiagnosticNode(x)::xs, acc) = countTestNodes(xs, acc);

    fun toString (Planned(test_count, nodes)) = 
            E.emitPlan(test_count) 
            ^ String.concat(map nodeToString nodes)
            ^ let 
                  val actual_count = countTestNodes(nodes, 0)
              in
                  if test_count > actual_count then 
                      E.emitDiagnostics(
                          "Looks like you planned " 
                          ^ Int.toString(test_count) 
                          ^ " but only ran " 
                          ^ Int.toString(actual_count) 
                          ^ ".")
                  else ""
              end 
      | toString (NoPlan(nodes)) = 
            String.concat(map nodeToString nodes)
            ^ E.emitPlan(countTestNodes(nodes, 0)); 

end;        
        
structure TAPDocument = TAPDocumentBuilder(TAPStringEmitter);        
        
(* -- Tests -- *)

fun test_builder () = print(
    TAPDocument.toString(
        TAPDocument.Planned(10, [
                TAPDocument.TestCaseNode(
                    Ok, 
                    1, 
                    "... passed", 
                    (Todo, "not done yet"),
                    ""
                ),
                TAPDocument.TestCaseNode(
                    NotOk, 
                    2, 
                    "... failed", 
                    (None, ""),
                    "Failed test ... failed\n     got: 5\nexpected: 10"
                )
            ]
        )
    )
);

test_builder();

fun test_emitter () = print(
    TAPStringEmitter.emitPlan(10) 
    ^ TAPStringEmitter.emitTestCase(Ok, 1, "... passed", (Todo, "not done yet"))
    ^ TAPStringEmitter.emitTestCase(NotOk, 2, "... failed", (None, ""))    
    ^ TAPStringEmitter.emitDiagnostics("foo\nbar\nbaz")
);

(* test_emitter(); *)

```
