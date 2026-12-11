CLASS zcl_ki3_repro DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CLASS-METHODS truth_table RETURNING VALUE(rv_result) TYPE string.
    CLASS-METHODS precedence RETURNING VALUE(rv_result) TYPE string.
    CLASS-METHODS with_not RETURNING VALUE(rv_result) TYPE string.
  PRIVATE SECTION.
    CLASS-METHODS equiv
      IMPORTING iv_a           TYPE i
                iv_b           TYPE i
      RETURNING VALUE(rv_bool) TYPE abap_bool.
ENDCLASS.

CLASS zcl_ki3_repro IMPLEMENTATION.

  METHOD equiv.
    IF iv_a = 1 EQUIV iv_b = 1.
      rv_bool = abap_true.
    ELSE.
      rv_bool = abap_false.
    ENDIF.
  ENDMETHOD.

  METHOD truth_table.
    " EQUIV is true when both operands have the same truth value
    rv_result = |00:{ equiv( iv_a = 0 iv_b = 0 ) } 01:{ equiv( iv_a = 0 iv_b = 1 ) } | &&
                |10:{ equiv( iv_a = 1 iv_b = 0 ) } 11:{ equiv( iv_a = 1 iv_b = 1 ) }|.
  ENDMETHOD.

  METHOD precedence.
    " EQUIV binds weaker than AND and OR: ( a = 1 AND b = 1 ) EQUIV ( c = 1 OR d = 1 )
    DATA(lv_a) = 1.
    DATA(lv_b) = 0.
    DATA(lv_c) = 0.
    DATA(lv_d) = 1.
    IF lv_a = 1 AND lv_b = 1 EQUIV lv_c = 1 OR lv_d = 1.
      rv_result = `true`.
    ELSE.
      rv_result = `false`.
    ENDIF.
  ENDMETHOD.

  METHOD with_not.
    DATA(lv_a) = 0.
    DATA(lv_b) = 1.
    rv_result = |{ xsdbool( NOT lv_a = 1 EQUIV lv_b = 1 ) }|.
  ENDMETHOD.

ENDCLASS.
