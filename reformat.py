import io, re

with io.open('ieee_paper.tex', 'r', encoding='utf-8') as f:
    text = f.read()

# Normalize \r\n to \n
text = text.replace('\r\n', '\n')

def get_table(label):
    match = re.search(r'\\begin\{table\*?\}.*?\\label\{' + label + r'\}.*?\\end\{table\*?\}', text, re.DOTALL)
    return match.group(0) if match else ""

t1 = get_table('tab:test_suite1')
t2 = get_table('tab:test_suite2')
t3 = get_table('tab:comparison')

# Remove them
text = text.replace(t1 + '\n\n', '')
text = text.replace(t1 + '\n', '')
text = text.replace(t1, '')

text = text.replace(t2 + '\n\n', '')
text = text.replace(t2 + '\n', '')
text = text.replace(t2, '')

text = text.replace(t3 + '\n\n', '')
text = text.replace(t3 + '\n', '')
text = text.replace(t3, '')

# Resize t1 and t2
t1 = t1.replace('\\begin{table*}', '\\begin{table}')
t1 = t1.replace('\\end{table*}', '\\end{table}')
t1 = re.sub(r'(\\begin\{tabular\}.*?\\end\{tabular\})', r'\\resizebox{\\columnwidth}{!}{%\n\1\n}', t1, flags=re.DOTALL)

t2 = re.sub(r'(\\begin\{tabular\}.*?\\end\{tabular\})', r'\\resizebox{\\columnwidth}{!}{%\n\1\n}', t2, flags=re.DOTALL)

# Ensure t3 is [t]
t3 = re.sub(r'\\begin\{table\*\}\[.*?\]', r'\\begin{table*}[t]', t3)

# Insert t1 and t2 right after "Comparison with State-of-the-Art" text
insertion_point = "and NIST-compliant cryptographic conditioning.\n"
text = text.replace(
    insertion_point,
    insertion_point + '\n' + t1 + '\n\n' + t2 + '\n'
)

# Insert t3 (Table 6) right after \FloatBarrier
text = text.replace(
    '\\FloatBarrier\n\\section{Conclusion}',
    '\\FloatBarrier\n\n' + t3 + '\n\n\\section{Conclusion}'
)

with io.open('ieee_paper.tex', 'w', encoding='utf-8') as f:
    f.write(text)
