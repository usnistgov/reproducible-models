import sys
from itertools import chain
from modulefinder import ModuleFinder

def name_criteria(name):
    return ((name not in sys.builtin_module_names)
            and (name not in sys.stdlib_module_names)
            and (name is not "__main__")) # I guess

def modules_used(script_path):
    finder = ModuleFinder()
    finder.run_script(script_path)
    return (name for name, mod in finder.modules.items() if  mod.__file__ is not None)

def bad_modules(script_path):
    finder = ModuleFinder()
    finder.run_script(script_path)
    return (name for name in finder.badmodules)

def unique(things):
 stuff=set()
 for t in things:
     if t not in stuff:
         stuff.add(t)
         yield t

def mod_deps(script_path):
    bases = (name.split(".")[0] for name
             in chain(modules_used(script_path), bad_modules(script_path)))
    return filter(name_criteria, unique(bases))

# FIXME: Find a better way! Or do things by hand
# TODO: apply known substitutions (e.g. jarvis -> jarvis_tools)
def are_in_file(names, script_path):
    res = set()
    to_check = set(names)
    with open(script_path, 'r') as f:
        for line in f:
            found = set()
            for n in to_check:
                if f" {n}" in line or f"\n{n}" in line: # ipython magics ugh
                    res.add(n)
                    found.add(n)
            to_check = set(x for x in to_check if x not in found)
    return res

"""
for use as a cli tool,
the cli arg should be a path to a python script
and the script prints the modules needed for the script at the path
"""
def main():
    script_path = sys.argv[1]
    print("non stdlib/builtin python top level modules")
    for module in mod_deps(script_path):
       print("\t", module)
    print()
    print("rough attempt at selecting those present in the script:")
    for module in are_in_file(mod_deps(script_path), script_path):
       print("\t", module)
