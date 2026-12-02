import re
import io

with io.open('ieee_paper.tex', 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Fix colors in TikZ diagrams
content = content.replace('fill=blue!8', 'fill=white')
content = content.replace('fill=green!15', 'fill=white')
content = content.replace('fill=red!12', 'fill=white')
content = content.replace('fill=green!10', 'fill=white')
content = content.replace('fill=gray!15', 'fill=white')
content = content.replace('fill=blue!10', 'fill=white')
content = content.replace('fill=yellow!10', 'fill=white')
content = content.replace('fill=orange!10', 'fill=white')
content = content.replace('fill=red!10', 'fill=white')
content = content.replace('bus/.style={-{Stealth[scale=1.2]}, ultra thick, accessblue}', 'bus/.style={-{Stealth[scale=1.2]}, ultra thick, black}')

# 2. Extract and move tables
table_pattern = re.compile(r'\\begin\{table\*?\}.*?\\end\{table\*?\}', re.DOTALL)
tables = table_pattern.findall(content)

# Remove tables from original positions
content = table_pattern.sub('', content)

# Remove stray comment
content = content.replace('% Utilization table already provided below (Table~\\ref{tab:utilization}).\n', '')

# Insert tables before bibliographystyle
tables_block = u"\n% --- Tables ---\n" + u"\n\n".join(tables) + u"\n\n"
content = content.replace(u'\\bibliographystyle{IEEEtran}', tables_block + u'\\bibliographystyle{IEEEtran}')

with io.open('ieee_paper.tex', 'w', encoding='utf-8') as f:
    f.write(content)
