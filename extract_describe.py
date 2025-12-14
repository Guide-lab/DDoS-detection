import json
from pathlib import Path

path = Path('Untitled1.ipynb')
nb = json.loads(path.read_text(encoding='utf-8'))
for cell in nb['cells']:
    if cell.get('cell_type') == 'code':
        source = ''.join(cell.get('source', []))
        if 'describe()' in source and 'Description' in source:
            print('--- cell start ---')
            print(source)
            for output in cell.get('outputs', []):
                if output.get('output_type') == 'stream':
                    print(''.join(output.get('text', [])))
            print('--- cell end ---')
            break
