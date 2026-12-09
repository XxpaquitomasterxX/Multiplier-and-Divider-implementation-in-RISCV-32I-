"""Minimal VCD reader for the multiplier waveforms (used by wave_plot.py).

read_vcd(path) -> {"scope.signal": [(t_ps, value), ...]}
  * scope is the innermost $scope name (e.g. "tb_mult_top", "uut")
  * vector values are ints; x/z bits are read as 0
"""


def read_vcd(path, t_max=None):
    codes = {}          # id code -> list of full names
    scope = []
    data = {}
    t = 0
    with open(path) as f:
        header = True
        for line in f:
            tok = line.split()
            if not tok:
                continue
            if header:
                if tok[0] == "$scope":
                    scope.append(tok[2])
                elif tok[0] == "$upscope":
                    scope.pop()
                elif tok[0] == "$var":
                    code, name = tok[3], tok[4]
                    full = f"{scope[-1]}.{name}" if scope else name
                    codes.setdefault(code, []).append(full)
                    data.setdefault(full, [])
                elif tok[0] == "$enddefinitions":
                    header = False
                continue
            c = line[0]
            if c == "#":
                t = int(line[1:])
                if t_max is not None and t > t_max:
                    break
            elif c == "b":
                val, code = tok[0][1:], tok[1]
                if code in codes:
                    v = int(val.replace("x", "0").replace("z", "0"), 2)
                    for n in codes[code]:
                        data[n].append((t, v))
            elif c in "01xz":
                code = line[1:].strip()
                if code in codes:
                    for n in codes[code]:
                        data[n].append((t, 1 if c == "1" else 0))
    return data


def value_at(ev, t):
    """Value of an event list at time t (last change at or before t)."""
    v = None
    for ta, va in ev:
        if ta > t:
            break
        v = va
    return v
