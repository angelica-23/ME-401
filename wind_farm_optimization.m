%% ME 401 - Wind Farm Spatial Layout & Wake Optimization Model
clear; clc; close all;
rng(42); % Reproducible random seed

%% 1. GLOBAL INPUTS, SITE PARAMETERS & TURBINE SPECS
site_elevation = 830;                          % Boise foothills elevation (m)
rho = 1.225 * exp(-site_elevation / 9350);     % Air density correction (kg/m^3)

N = 16;                                        % Number of turbines (40 MW total)
D = 100;                                       % Rotor diameter (m)
A = pi * (D / 2)^2;                            % Rotor swept area (m^2)
P_rated = 2500;                                % Rated turbine power (kW)
V_in = 3.5; V_rat = 12.0; V_out = 25.0;        % Operating wind speeds (m/s)
Cp = 0.42;                                     % Power coefficient
Ct = 0.80;                                     % Thrust coefficient
k_wake = 0.075;                                % Onshore wake decay constant

site_size = 2500;                              % 2,500 m x 2,500 m site boundary
min_dist = 5 * D;                              % 5D minimum proximity safety limit (500 m)

% 16-Direction Wind Rose (Angles in deg, Speeds in m/s, Normalized Probabilities)
theta_vec = linspace(0, 337.5, 16);
V_inf_vec = [9.5, 8.8, 7.2, 6.5, 6.2, 6.8, 7.5, 8.2, 10.2, 9.8, 8.0, 7.0, 6.4, 6.8, 7.9, 9.0];
prob_vec  = [0.11, 0.08, 0.04, 0.03, 0.03, 0.04, 0.05, 0.07, 0.14, 0.12, 0.06, 0.04, 0.03, 0.04, 0.05, 0.07];
prob_vec  = prob_vec / sum(prob_vec);

% Economic & Emissions Parameters
cost_per_kW = 1500;                            % Utility-scale CAPEX ($/kW)
ppa_rate = 0.04;                               % Wholesale electricity rate ($/kWh)
grid_co2_factor = 0.386;                       % Grid emission factor (kg CO2/kWh)

%% 2. BASELINE REGULAR GRID (4x4 ARRAY) & IDEAL AEP
grid_pts = linspace(350, 2150, 4);             % 600 m uniform spacing (>= 500 m)
[Xb_mat, Yb_mat] = meshgrid(grid_pts, grid_pts);
X_base = Xb_mat(:);
Y_base = Yb_mat(:);

[base_aep, base_P_dir] = evaluate_farm_aep(X_base, Y_base, theta_vec, V_inf_vec, ...
    prob_vec, D, A, P_rated, V_in, V_rat, V_out, Cp, Ct, k_wake, rho);

% Ideal AEP (Zero wake interaction baseline)
ideal_aep = 0;
for m = 1:length(theta_vec)
    v = V_inf_vec(m);
    if v >= V_in && v < V_rat
        p_single = min(0.5 * rho * A * Cp * v^3 / 1000, P_rated);
    elseif v >= V_rat && v < V_out
        p_single = P_rated;
    else
        p_single = 0;
    end
    ideal_aep = ideal_aep + (N * p_single * 8760 * prob_vec(m));
end

%% 3. CONSTRAINED SPATIAL OPTIMIZATION LOOP
X_opt = X_base;
Y_opt = Y_base;
opt_aep = base_aep;
opt_P_dir = base_P_dir;

n_iters = 600;
aep_history = zeros(n_iters + 1, 1);
aep_history(1) = opt_aep / 1e6;

for iter = 1:n_iters
    step = 450 * ((1 - iter / n_iters)^1.5) + 25;
    k_move = randi([1, 3]);
    idx_move = randperm(N, k_move);
    
    X_cand = X_opt;
    Y_cand = Y_opt;
    X_cand(idx_move) = X_cand(idx_move) + (2 * rand(k_move, 1) - 1) * step;
    Y_cand(idx_move) = Y_cand(idx_move) + (2 * rand(k_move, 1) - 1) * step;
    
    if is_valid_layout(X_cand, Y_cand, site_size, min_dist)
        [cand_aep, cand_P_dir] = evaluate_farm_aep(X_cand, Y_cand, theta_vec, ...
            V_inf_vec, prob_vec, D, A, P_rated, V_in, V_rat, V_out, Cp, Ct, k_wake, rho);
        if cand_aep > opt_aep
            opt_aep = cand_aep;
            opt_P_dir = cand_P_dir;
            X_opt = X_cand;
            Y_opt = Y_cand;
        end
    end
    aep_history(iter + 1) = opt_aep / 1e6;
end

%% 4. PERFORMANCE, ECONOMIC & EMISSIONS METRICS
farm_capacity_kW = N * P_rated;
wake_loss_base = (1 - base_aep / ideal_aep) * 100;
wake_loss_opt  = (1 - opt_aep / ideal_aep) * 100;
wake_eff_opt   = (opt_aep / ideal_aep) * 100;
aep_gain_pct   = ((opt_aep - base_aep) / base_aep) * 100;
cf_opt         = (opt_aep / (farm_capacity_kW * 8760)) * 100;

capex_total    = farm_capacity_kW * cost_per_kW;
rev_opt        = opt_aep * ppa_rate;
extra_rev      = (opt_aep - base_aep) * ppa_rate;
simple_payback = capex_total / rev_opt;
co2_offset_tons = (opt_aep * grid_co2_factor) / 1000;

fprintf('==============================================================\n');
fprintf('   ME 401 WIND FARM SPATIAL OPTIMIZATION RESULTS SUMMARY\n');
fprintf('==============================================================\n');
fprintf('Site Air Density (z = %d m):        %.3f kg/m^3\n', site_elevation, rho);
fprintf('Total Farm Rated Capacity:          %.1f MW (%d Turbines)\n', farm_capacity_kW/1000, N);
fprintf('Ideal AEP (No Wakes):               %.2f GWh/yr\n', ideal_aep/1e6);
fprintf('Baseline Grid AEP:                  %.2f GWh/yr (Wake Loss: %.2f%%)\n', base_aep/1e6, wake_loss_base);
fprintf('Optimized Staggered Layout AEP:     %.2f GWh/yr (Wake Loss: %.2f%%)\n', opt_aep/1e6, wake_loss_opt);
fprintf('Net AEP Yield Improvement:          +%.2f%% (+%.2f GWh/yr)\n', aep_gain_pct, (opt_aep - base_aep)/1e6);
fprintf('Optimized Farm Wake Efficiency:     %.2f%%\n', wake_eff_opt);
fprintf('Optimized Farm Capacity Factor:     %.2f%%\n', cf_opt);
fprintf('Total Installed CAPEX:              $%.2fM\n', capex_total/1e6);
fprintf('Optimized Annual Revenue:           $%.2fM/yr (+$%.0f/yr gain)\n', rev_opt/1e6, extra_rev);
fprintf('Simple Payback Period:              %.2f years\n', simple_payback);
fprintf('Annual CO2 Emissions Displaced:     %.0f metric tons/yr\n', co2_offset_tons);
fprintf('==============================================================\n');

%% 5. GENERATE 4-PANEL ENGINEERING VISUALIZATION
figure('Name', 'ME 401 Wind Farm Optimization Results', 'Position', [80, 80, 1250, 850], 'Color', 'w');

% Panel 1: Baseline vs. Optimized Spatial Layout with 5D Safety Circles
subplot(2, 2, 1);
hold on; grid on; axis equal;
phi = linspace(0, 2*pi, 60);
for i = 1:N
    plot(X_opt(i) + (min_dist/2)*cos(phi), Y_opt(i) + (min_dist/2)*sin(phi), ...
        '--', 'Color', [0.85, 0.33, 0.1, 0.45], 'LineWidth', 1.0);
end
scatter(X_base, Y_base, 65, 'b', 's', 'filled', 'DisplayName', 'Baseline 4x4 Grid');
scatter(X_opt, Y_opt, 85, [0.85, 0.2, 0.1], '^', 'filled', 'DisplayName', 'Optimized Layout');
xlim([0, site_size]); ylim([0, site_size]);
xlabel('East-West X Position (m)'); ylabel('North-South Y Position (m)');
title('Spatial Layout Comparison (Dashed = 5D Clearance)');
legend('Location', 'southwest');

% Panel 2: 2D Flow Field Velocity Deficit Heatmap (Dominant Wind Direction)
subplot(2, 2, 2);
[~, dom_idx] = max(prob_vec);
dom_theta = theta_vec(dom_idx);
dom_V = V_inf_vec(dom_idx);
[x_mesh, y_mesh] = meshgrid(0:25:site_size, 0:25:site_size);
V_field = compute_2d_velocity_field(x_mesh, y_mesh, X_opt, Y_opt, dom_theta, dom_V, D, Ct, k_wake);
contourf(x_mesh, y_mesh, V_field, 25, 'LineStyle', 'none');
hold on;
scatter(X_opt, Y_opt, 55, 'k', 'filled');
cb = colorbar; cb.Label.String = 'Effective Wind Speed (m/s)';
colormap(parula);
axis equal; xlim([0, site_size]); ylim([0, site_size]);
xlabel('East-West X Position (m)'); ylabel('North-South Y Position (m)');
title(sprintf('2D Wake Velocity Field (\\theta = %.1f^\\circ, V_\\infty = %.1f m/s)', dom_theta, dom_V));

% Panel 3: Directional Farm Power Output (Polar Rose)
subplot(2, 2, 3);
polarplot(deg2rad([theta_vec, theta_vec(1)]), [base_P_dir, base_P_dir(1)]/1000, ...
    '-ob', 'LineWidth', 1.5, 'DisplayName', 'Baseline Grid (MW)');
hold on;
polarplot(deg2rad([theta_vec, theta_vec(1)]), [opt_P_dir, opt_P_dir(1)]/1000, ...
    '-^r', 'LineWidth', 1.8, 'DisplayName', 'Optimized Layout (MW)');
title('Directional Farm Power Output Across Wind Rose (MW)');
legend('Location', 'southoutside');

% Panel 4: Optimization Convergence Curve
subplot(2, 2, 4);
plot(0:n_iters, aep_history, 'LineWidth', 2, 'Color', [0.1, 0.55, 0.3]);
grid on;
xlabel('Optimization Iteration'); ylabel('Annual Energy Production (GWh/yr)');
title(sprintf('Optimization Convergence (+%.2f%% AEP Gain)', aep_gain_pct));

%% LOCAL FUNCTIONS
function [total_aep, P_dir] = evaluate_farm_aep(X, Y, theta_vec, V_inf_vec, prob_vec, ...
    D, A, P_rated, V_in, V_rat, V_out, Cp, Ct, k_wake, rho)
    N = length(X);
    num_dirs = length(theta_vec);
    total_aep = 0;
    P_dir = zeros(1, num_dirs);
    
    for m = 1:num_dirs
        rad = deg2rad(theta_vec(m));
        v_inf = V_inf_vec(m);
        
        % 2D Coordinate rotation into wind-aligned frame
        x_rot = X * cos(rad) + Y * sin(rad);
        y_rot = -X * sin(rad) + Y * cos(rad);
        
        [~, order] = sort(x_rot, 'ascend');
        v_eff = v_inf * ones(N, 1);
        
        % Jensen wake deficit & RSS multi-wake combination
        for idx_j = 1:N
            j = order(idx_j);
            sum_sq = 0;
            for idx_i = 1:(idx_j - 1)
                i = order(idx_i);
                dx = x_rot(j) - x_rot(i);
                dy = abs(y_rot(j) - y_rot(i));
                r_wake = (D + 2 * k_wake * dx) / 2;
                if (dx > 0) && (dy <= r_wake)
                    deficit = (1 - sqrt(1 - Ct)) * (D / (D + 2 * k_wake * dx))^2;
                    sum_sq = sum_sq + deficit^2;
                end
            end
            v_eff(j) = v_inf * (1 - sqrt(sum_sq));
        end
        
        % Piecewise power curve evaluation
        p_turb = zeros(N, 1);
        idx_cubic = (v_eff >= V_in) & (v_eff < V_rat);
        idx_rated = (v_eff >= V_rat) & (v_eff < V_out);
        p_turb(idx_cubic) = min(0.5 * rho * A * Cp .* (v_eff(idx_cubic).^3) / 1000, P_rated);
        p_turb(idx_rated) = P_rated;
        
        P_dir(m) = sum(p_turb);
        total_aep = total_aep + P_dir(m) * 8760 * prob_vec(m);
    end
end

function valid = is_valid_layout(X, Y, site_size, min_dist)
    if any(X < 0) || any(X > site_size) || any(Y < 0) || any(Y > site_size)
        valid = false;
        return;
    end
    N = length(X);
    dist_mat = hypot(X - X', Y - Y');
    dist_mat(1:N+1:end) = inf;
    valid = min(dist_mat(:)) >= min_dist;
end

function V_field = compute_2d_velocity_field(x_mesh, y_mesh, X, Y, theta_deg, V_inf, D, Ct, k_wake)
    rad = deg2rad(theta_deg);
    x_grid_rot = x_mesh * cos(rad) + y_mesh * sin(rad);
    y_grid_rot = -x_mesh * sin(rad) + y_mesh * cos(rad);
    
    x_turb_rot = X * cos(rad) + Y * sin(rad);
    y_turb_rot = -X * sin(rad) + Y * cos(rad);
    
    sum_sq_deficits = zeros(size(x_mesh));
    for i = 1:length(X)
        dx = x_grid_rot - x_turb_rot(i);
        dy = abs(y_grid_rot - y_turb_rot(i));
        r_wake = (D + 2 * k_wake * dx) / 2;
        in_wake = (dx > 0) & (dy <= r_wake);
        
        deficit = zeros(size(x_mesh));
        deficit(in_wake) = (1 - sqrt(1 - Ct)) * (D ./ (D + 2 * k_wake * dx(in_wake))).^2;
        sum_sq_deficits = sum_sq_deficits + deficit.^2;
    end
    V_field = V_inf * (1 - sqrt(sum_sq_deficits));
end

%% 5. GENERATE SEPARATE HIGH-RESOLUTION ENGINEERING FIGURES

% --- FIGURE 2 IN REPORT: Spatial Layout Comparison (Baseline vs. Optimized) ---
fig1 = figure('Name', 'Figure 1 - Spatial Layout Comparison', 'Position', [100, 100, 720, 620], 'Color', 'w');
hold on; grid on; axis equal;
phi = linspace(0, 2*pi, 80);
for i = 1:N
    h_circ = plot(X_opt(i) + (min_dist/2)*cos(phi), Y_opt(i) + (min_dist/2)*sin(phi), ...
        '--', 'Color', [0.85, 0.33, 0.1, 0.45], 'LineWidth', 1.1);
end
h_base = scatter(X_base, Y_base, 80, 'b', 's', 'filled');
h_opt  = scatter(X_opt, Y_opt, 100, [0.85, 0.2, 0.1], '^', 'filled');
xlim([0, site_size]); ylim([0, site_size]);
xlabel('East-West X Position (m)', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('North-South Y Position (m)', 'FontSize', 11, 'FontWeight', 'bold');
title('Spatial Layout Comparison: Baseline Grid vs. Optimized Staggered Array', 'FontSize', 12);
legend([h_base, h_opt, h_circ], {'Baseline 4x4 Grid', 'Optimized Layout', '5D Minimum Spacing Radius (250 m)'}, ...
    'Location', 'southwest', 'FontSize', 10);
exportgraphics(fig1, 'fig1_spatial_layout.png', 'Resolution', 300);

% --- FIGURE 3 IN REPORT: 2D Flow Field Velocity Deficit Heatmap ---
fig2 = figure('Name', 'Figure 2 - 2D Wake Velocity Field', 'Position', [150, 100, 760, 620], 'Color', 'w');
[~, dom_idx] = max(prob_vec);
dom_theta = theta_vec(dom_idx);
dom_V = V_inf_vec(dom_idx);
[x_mesh, y_mesh] = meshgrid(0:20:site_size, 0:20:site_size);
V_field = compute_2d_velocity_field(x_mesh, y_mesh, X_opt, Y_opt, dom_theta, dom_V, D, Ct, k_wake);
contourf(x_mesh, y_mesh, V_field, 30, 'LineStyle', 'none');
hold on;
scatter(X_opt, Y_opt, 70, 'k', 'filled');
cb = colorbar; 
cb.Label.String = 'Effective Wind Speed V_{eff} (m/s)';
cb.Label.FontSize = 11; cb.Label.FontWeight = 'bold';
colormap(parula);
axis equal; xlim([0, site_size]); ylim([0, site_size]);
xlabel('East-West X Position (m)', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('North-South Y Position (m)', 'FontSize', 11, 'FontWeight', 'bold');
title(sprintf('2D Wake Velocity Deficit Field (\\theta = %.1f^\\circ, V_\\infty = %.1f m/s)', dom_theta, dom_V), 'FontSize', 12);
exportgraphics(fig2, 'fig2_wake_heatmap.png', 'Resolution', 300);

% --- FIGURE 4 IN REPORT: Directional Farm Power Output (Polar Wind Rose) ---
fig3 = figure('Name', 'Figure 3 - Directional Power Rose', 'Position', [200, 100, 700, 620], 'Color', 'w');
polarplot(deg2rad([theta_vec, theta_vec(1)]), [base_P_dir, base_P_dir(1)]/1000, ...
    '-ob', 'LineWidth', 1.6, 'MarkerSize', 6, 'DisplayName', 'Baseline 4x4 Grid (MW)');
hold on;
polarplot(deg2rad([theta_vec, theta_vec(1)]), [opt_P_dir, opt_P_dir(1)]/1000, ...
    '-^r', 'LineWidth', 2.0, 'MarkerSize', 7, 'DisplayName', 'Optimized Staggered Layout (MW)');
title('Directional Farm Power Output Across 16-Sector Wind Rose (MW)', 'FontSize', 12);
legend('Location', 'southoutside', 'FontSize', 10);
exportgraphics(fig3, 'fig3_directional_rose.png', 'Resolution', 300);

% --- FIGURE 5 IN REPORT: Evolutionary Optimization Convergence Curve ---
fig4 = figure('Name', 'Figure 4 - Optimization Convergence', 'Position', [250, 100, 720, 520], 'Color', 'w');
plot(0:n_iters, aep_history, 'LineWidth', 2.2, 'Color', [0.1, 0.55, 0.3]);
grid on;
xlabel('Optimization Iteration', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Annual Energy Production (GWh/yr)', 'FontSize', 11, 'FontWeight', 'bold');
title(sprintf('Evolutionary Optimization Convergence (+%.2f%% Net AEP Gain)', aep_gain_pct), 'FontSize', 12);
exportgraphics(fig4, 'fig4_convergence_curve.png', 'Resolution', 300);

% --- PRINT APPENDIX A COORDINATE TABLE TO COMMAND WINDOW ---
fprintf('\n--- APPENDIX A: TURBINE COORDINATES (m) ---\n');
fprintf('Turbine | X_base  | Y_base  | X_opt   | Y_opt\n');
for i = 1:N
    fprintf('  T%02d   | %7.1f | %7.1f | %7.1f | %7.1f\n', i, X_base(i), Y_base(i), X_opt(i), Y_opt(i));
end
