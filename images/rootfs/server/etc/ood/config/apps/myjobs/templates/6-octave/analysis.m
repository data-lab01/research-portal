% Example: solve a linear system and save a plot as PDF. Replace with your own work.
warning('off', 'Octave:gnuplot-graphics');   % batch jobs have no screen: plots go straight to files
A = magic(4) + eye(4); b = (1:4)';
x = A \ b
t = linspace(0, 2*pi, 200);
h = figure('visible', 'off'); plot(t, sin(t)); title('sin(t)');
print(h, 'sine.pdf', '-dpdf');
disp('Saved sine.pdf');
