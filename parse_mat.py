#!/usr/bin/env python3
"""Simple parser for Octave text .mat format - extracts specific arrays."""
import numpy as np
import os

def extract_array(lines, start_idx, name):
    """Extract a matrix/array by name starting from '# name: name' line."""
    idx = start_idx
    while idx < len(lines):
        line = lines[idx].strip()
        if line == f'# name: {name}':
            # Found it, read type
            idx += 1
            type_line = lines[idx].strip()
            vtype = type_line.split('# type:')[1].strip()
            idx += 1
            
            if vtype == 'matrix':
                # Read rows, columns
                rows_line = lines[idx].strip()
                idx += 1
                cols_line = lines[idx].strip()
                idx += 1
                rows = int(rows_line.split(':')[1].strip())
                cols = int(cols_line.split(':')[1].strip())
                # Read data
                data = []
                while idx < len(lines) and not lines[idx].strip().startswith('#'):
                    vals = lines[idx].strip().split()
                    if vals:
                        data.extend([float(v) for v in vals])
                    idx += 1
                return np.array(data).reshape(rows, cols), idx
            elif vtype == 'cell':
                # Read rows, columns
                rows_line = lines[idx].strip()
                idx += 1
                cols_line = lines[idx].strip()
                idx += 1
                rows = int(rows_line.split(':')[1].strip())
                cols = int(cols_line.split(':')[1].strip())
                elements = []
                for _ in range(rows * cols):
                    # Each element: # name: <cell-element>, # type: sq_string, ...
                    # Skip to find the element
                    while idx < len(lines) and not lines[idx].strip().startswith('# name: <cell-element>'):
                        idx += 1
                    idx += 1  # skip # name: <cell-element>
                    # Read type
                    type_line = lines[idx].strip()
                    idx += 1
                    etype = type_line.split('# type:')[1].strip()
                    if etype == 'sq_string':
                        # Read elements, length, data
                        idx += 1  # skip # elements
                        elems_line = lines[idx].strip()
                        idx += 1
                        length_line = lines[idx].strip()
                        idx += 1
                        length = int(length_line.split(':')[1].strip())
                        idx += 1
                        chars = []
                        while len(chars) < length and idx < len(lines):
                            chars.extend(list(lines[idx].strip()))
                            idx += 1
                        elements.append(''.join(chars[:length]))
                    else:
                        # Skip unknown element type
                        while idx < len(lines) and not lines[idx].strip().startswith('# name:'):
                            idx += 1
                        elements.append(None)
                return elements, idx
        idx += 1
    return None, len(lines)


def parse_mat(filepath):
    """Parse Octave text .mat file."""
    with open(filepath, 'r') as f:
        lines = f.readlines()
    
    result = {}
    
    # Extract top-level fields
    for name in ['modulations', 'detectorNames', 'snrDb']:
        arr, _ = extract_array(lines, 0, name)
        if arr is not None:
            result[name] = arr
    
    # Extract perModulation cell array
    perMod, _ = extract_array(lines, 0, 'perModulation')
    result['perModulation'] = perMod
    
    return result, lines

if __name__ == '__main__':
    mat_path = 'results/research_experiment_results.mat'
    result, lines = parse_mat(mat_path)
    
    print("Top-level keys:", list(result.keys()))
    print(f"modulations: {result.get('modulations')}")
    print(f"detectorNames: {result.get('detectorNames')}")
    print(f"snrDb: {result.get('snrDb')}")
    print(f"perModulation: {len(result.get('perModulation', []))} elements")
    
    # Check first modulation structure
    if result.get('perModulation'):
        print(f"\nFirst mod type: {type(result['perModulation'][0])}")
        if isinstance(result['perModulation'][0], str):
            print(f"  First mod: {result['perModulation'][0]}")
