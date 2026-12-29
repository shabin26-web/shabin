"""Rebuild GroupMessageDesk.html: python build.py path/to/xlsx.mini.min.js (npm @e965/xlsx 0.20.3)"""
import pathlib, sys
here = pathlib.Path(__file__).parent
lib = pathlib.Path(sys.argv[1]).read_text("utf-8").replace("</script", "<\\/script")
page = (here / "app.src.html").read_text("utf-8")
assert page.count("/*XLSX_LIB*/") == 1
(here / "GroupMessageDesk.html").write_text(page.replace("/*XLSX_LIB*/", lib), "utf-8")
