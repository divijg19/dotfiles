type == "array" and length > 0 and all(.[];
  (.name | test("^[a-zA-Z0-9_.-]+\\z")) and .name != "." and .name != ".." and
  (.archived | type) == "boolean" and (.fork | type) == "boolean")
