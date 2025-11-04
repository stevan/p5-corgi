```scheme

(require-extension structures)
(require-extension coerce) 

;; define out signatures

(define-signature TAP-emitter-sig
    emit-ok
    emit-not-ok
    emit-header
    emit-footer
    emit-error-message)
    
(define-signature TAP-test-builder-sig
    build-ok-test
    build-is-test)

(define-signature TAP-test-simple-sig
    ok is isnt)

;; define structure

(define TAP-string-emitter
    (structure (TAP-emitter-sig)    
            
        (define (emit-ok test-count message)
            (string-append "ok " (number->string test-count) " - " message "\n"))

        (define (emit-not-ok test-count message error-message)
            (string-append "not ok " (number->string test-count) " - " message "\n" error-message))

        (define (emit-header num-tests)
            (string-append "1.." (number->string num-tests) "\n"))

        (define (emit-footer num-tests test-count)
            (if (= num-tests test-count)
                ""
                (string-append 
                    "# Looks like you planned " 
                    (number->string num-tests) 
                    " tests but ran " 
                    (number->string test-count) ".\n")))    

        (define (emit-error-message message . args)
            (if (null? args)
                (string-append "#   Failed test " message "\n")
            ;; else 
                (string-append 
                    (string-append "#   Failed test " message "\n")
                    (string-append "#        got: " (coerce (car args) 'string) "\n")
                    (string-append "#   expected: " (coerce (cadr args) 'string) "\n"))))
    )) 
    
;; define functors    
    
(define-functor (TAP-test-builder (s TAP-emitter-sig)) ((export build-ok-test build-is-test))

    (define (build-ok-test bool message)
        (lambda (test-count) 
            (if bool
                (emit-ok     test-count message)
                (emit-not-ok test-count message (emit-error-message message)))))

    (define (build-is-test comparator message got expected)
        (lambda (test-count) 
            (if (comparator got expected)
                (emit-ok     test-count message)
                (emit-not-ok test-count message (emit-error-message message got expected)))))        
)

(define-functor (TAP-test-simple (s TAP-test-builder-sig)) ((export ok is isnt))
    
    (define (ok bool message) 
        (build-ok-test bool message))

    (define (is got expected message)
        (build-is-test 
            (lambda (x y) (equal? x y))
            message got expected))
        
    (define (isnt got expected message)
        (build-is-test 
            (lambda (x y) (not (equal? x y)))
            message got expected))    
    
)

;; run a few tests 

(display "------------------------------------------\n")
(display "-- testing TAP-string-emitter\n")
(display "------------------------------------------\n")

(in-structure TAP-string-emitter ((import emit-ok emit-not-ok emit-error-message))
    (display (emit-ok 1 "... hello there"))
    (display (emit-not-ok 2 "... hello there again" (emit-error-message "... hello there again")))    
)

(display "\n------------------------------------------\n")
(display "-- testing test-builder\n")
(display "------------------------------------------\n")

(define test-builder (TAP-test-builder TAP-string-emitter))

(in-structure test-builder ((import build-ok-test build-is-test))
    (display ((build-ok-test #t "... pass") 1))
    (display ((build-ok-test #f "... fail") 2))    
)

(display "------------------------------------------\n")
(display "-- testing test-simple\n")
(display "------------------------------------------\n")

(define test-simple (TAP-test-simple test-builder))

(in-structure test-simple ((import ok is isnt))
    (display ((ok #t "... pass") 1))
    (display ((ok #f "... fail") 2))    
    (display ((is 5 5 "... pass") 3))        
    (display ((is 5 6 "... fail") 4))            
)

(display "------------------------------------------\n")


```
