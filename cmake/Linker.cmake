macro(life_configure_linker project_name)
  set(life_USER_LINKER_OPTION
    "DEFAULT"
      CACHE STRING "Linker to be used")
    set(life_USER_LINKER_OPTION_VALUES "DEFAULT" "SYSTEM" "LLD" "GOLD" "BFD" "MOLD" "SOLD" "APPLE_CLASSIC" "MSVC")
  set_property(CACHE life_USER_LINKER_OPTION PROPERTY STRINGS ${life_USER_LINKER_OPTION_VALUES})
  list(
    FIND
    life_USER_LINKER_OPTION_VALUES
    ${life_USER_LINKER_OPTION}
    life_USER_LINKER_OPTION_INDEX)

  if(${life_USER_LINKER_OPTION_INDEX} EQUAL -1)
    message(
      STATUS
        "Using custom linker: '${life_USER_LINKER_OPTION}', explicitly supported entries are ${life_USER_LINKER_OPTION_VALUES}")
  endif()

  set_target_properties(${project_name} PROPERTIES LINKER_TYPE "${life_USER_LINKER_OPTION}")
endmacro()
