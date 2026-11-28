classdef StackerGeometry3D
    % StackerGeometry3D — параметрическая демо-модель штабелёра (мм).
    % Корпус, мачта, вилы, колёса из struct с полями геометрии профиля.

    methods (Static)
        function geo = defaultGeo()
            % Резервные размеры, если в newMachine нет геометрии.
            geo = struct( ...
                'mast_height_mm', 2800, ...
                'fork_length_mm', 1100, ...
                'body_length_mm', 2500, ...
                'body_width_mm', 1200);
        end

        function geo = geoFromMachine(machine, profile)
            % Извлечь и нормализовать геометрию из строки newMachine / аналога.
            if nargin < 2
                profile = [];
            end
            geo = nrtkk.StackerGeometry3D.defaultGeo();
            if ~isempty(profile) && isobject(profile)
                cols = string({profile.data.extrapolation.geometryColumns{:}});
            else
                cols = ["mast_height_mm", "fork_length_mm", ...
                    "body_length_mm", "body_width_mm"];
            end
            for k = 1:numel(cols)
                col = cols(k);
                v = nrtkk.StackerGeometry3D.readScalar(machine, col);
                if ~isnan(v) && v > 0
                    geo.(col) = v;
                end
            end
            geo = nrtkk.StackerGeometry3D.sanitizeGeo(geo);
        end

        function geo = geoFromDesignResult(designResult, profile)
            % Геометрия нового ТС после экстраполяции (DesignResult).
            if isempty(designResult) || ~isfield(designResult, 'newMachine')
                geo = nrtkk.StackerGeometry3D.defaultGeo();
                geo = nrtkk.StackerGeometry3D.sanitizeGeo(geo);
                return;
            end
            geo = nrtkk.StackerGeometry3D.geoFromMachine(designResult.newMachine, profile);
        end

        function model = build(geo)
            % Построить сетки частей: body, mast, forks, wheels (вершины в мм).
            geo = nrtkk.StackerGeometry3D.sanitizeGeo(geo);

            mastH = geo.mast_height_mm;
            forkL = geo.fork_length_mm;
            bodyL = geo.body_length_mm;
            bodyW = geo.body_width_mm;

            wheelR = max(120, min(220, 0.14 * bodyW + 90));
            cabinH = min(1300, max(700, 0.32 * mastH));
            forkTh = max(45, min(90, 0.05 * bodyW));
            forkGap = max(160, min(320, 0.22 * bodyW));
            mastW = max(70, min(140, 0.08 * bodyW));
            mastD = max(60, min(120, 0.07 * bodyW));

            z0 = wheelR;
            bodyOrigin = [0, -bodyW / 2, z0];
            bodyDims = [bodyL * 0.88, bodyW, cabinH];
            [vBody, fBody] = nrtkk.StackerGeometry3D.boxMesh(bodyOrigin, bodyDims);

            mastX0 = bodyL * 0.72;
            mastOrigin = [mastX0, -mastW / 2, z0 + cabinH * 0.15];
            mastDims = [mastD, mastW, mastH - cabinH * 0.15];
            [vMast, fMast] = nrtkk.StackerGeometry3D.boxMesh(mastOrigin, mastDims);

            forkZ = z0 + cabinH * 0.15 + mastH * 0.62;
            forkY1 = -(forkGap / 2 + forkTh);
            forkY2 = forkGap / 2;
            forkX0 = mastX0 + mastD * 0.35;
            [vFork1, fFork1] = nrtkk.StackerGeometry3D.boxMesh( ...
                [forkX0, forkY1, forkZ], [forkL, forkTh, forkTh * 0.85]);
            [vFork2, fFork2] = nrtkk.StackerGeometry3D.boxMesh( ...
                [forkX0, forkY2, forkZ], [forkL, forkTh, forkTh * 0.85]);
            vForks = [vFork1; vFork2];
            fForks = [fFork1; fFork2 + size(vFork1, 1)];

            wheelLen = max(80, bodyW * 0.18);
            wheelCenters = [
                bodyL * 0.18, -bodyW * 0.42, wheelR * 0.5;
                bodyL * 0.18,  bodyW * 0.42, wheelR * 0.5;
                bodyL * 0.78, -bodyW * 0.42, wheelR * 0.5;
                bodyL * 0.78,  bodyW * 0.42, wheelR * 0.5];
            vWheels = zeros(0, 3);
            fWheels = zeros(0, 3);
            for iw = 1:size(wheelCenters, 1)
                cx = wheelCenters(iw, 1);
                cy = wheelCenters(iw, 2);
                cz = wheelCenters(iw, 3);
                orig = [cx - wheelLen / 2, cy - wheelR, cz - wheelR];
                dims = [wheelLen, 2 * wheelR, 2 * wheelR];
                [vw, fw] = nrtkk.StackerGeometry3D.boxMesh(orig, dims);
                offset = size(vWheels, 1);
                vWheels = [vWheels; vw]; %#ok<AGROW>
                fWheels = [fWheels; fw + offset]; %#ok<AGROW>
            end

            model = struct();
            model.geo = geo;
            model.units = 'mm';
            model.parts = struct( ...
                'body', struct('V', vBody, 'F', fBody), ...
                'mast', struct('V', vMast, 'F', fMast), ...
                'forks', struct('V', vForks, 'F', fForks), ...
                'wheels', struct('V', vWheels, 'F', fWheels));
            model.bounds = nrtkk.StackerGeometry3D.computeBounds(model);
        end

        function [V, F] = combinedMesh(model)
            % Одна триангулированная сетка для stlwrite.
            V = zeros(0, 3);
            F = zeros(0, 3);
            partNames = fieldnames(model.parts);
            for i = 1:numel(partNames)
                p = model.parts.(partNames{i});
                off = size(V, 1);
                V = [V; p.V]; %#ok<AGROW>
                tri = nrtkk.StackerGeometry3D.triangulateFaces(p.F);
                F = [F; tri + off]; %#ok<AGROW>
            end
        end

        function plotModel(ax, model)
            % Отрисовка на axes (rotate3d снаружи).
            if nargin < 2 || isempty(model)
                return;
            end
            if nargin < 1 || ~ishandle(ax)
                return;
            end
            cla(ax);
            hold(ax, 'on');
            colors = struct('body', [0.55 0.62 0.72], ...
                'mast', [0.72 0.74 0.78], ...
                'forks', [0.85 0.55 0.25], ...
                'wheels', [0.25 0.25 0.28]);
            names = fieldnames(model.parts);
            for i = 1:numel(names)
                nm = names{i};
                p = model.parts.(nm);
                if isfield(colors, nm)
                    fc = colors.(nm);
                else
                    fc = [0.7 0.7 0.7];
                end
                patch(ax, 'Vertices', p.V, 'Faces', p.F, ...
                    'FaceColor', fc, 'EdgeColor', [0.35 0.35 0.38], ...
                    'FaceAlpha', 0.92, 'LineWidth', 0.25);
            end
            axis(ax, 'equal');
            grid(ax, 'on');
            view(ax, 35, 22);
            xlabel(ax, 'X (мм)');
            ylabel(ax, 'Y (мм)');
            zlabel(ax, 'Z (мм)');
            b = model.bounds;
            if all(isfinite(b))
                pad = max(200, 0.05 * max(b(2:2:6) - b(1:2:6)));
                xlim(ax, [b(1) - pad, b(2) + pad]);
                ylim(ax, [b(3) - pad, b(4) + pad]);
                zlim(ax, [b(5), b(6) + pad]);
            end
            hold(ax, 'off');
        end

        function geo = readGeoFromStruct(vals)
            % vals — struct с полями geometryColumns (для GUI / тестов).
            geo = nrtkk.StackerGeometry3D.defaultGeo();
            flds = fieldnames(geo);
            for i = 1:numel(flds)
                f = flds{i};
                if isfield(vals, f)
                    geo.(f) = vals.(f);
                end
            end
            geo = nrtkk.StackerGeometry3D.sanitizeGeo(geo);
        end
    end

    methods (Static, Access = private)
        function geo = sanitizeGeo(geo)
            d = nrtkk.StackerGeometry3D.defaultGeo();
            fn = fieldnames(d);
            for i = 1:numel(fn)
                f = fn{i};
                if ~isfield(geo, f) || isempty(geo.(f)) || ~isfinite(double(geo.(f)))
                    geo.(f) = d.(f);
                else
                    geo.(f) = double(geo.(f));
                end
            end
            geo.mast_height_mm = max(1500, min(6000, geo.mast_height_mm));
            geo.fork_length_mm = max(600, min(2500, geo.fork_length_mm));
            geo.body_length_mm = max(1500, min(4500, geo.body_length_mm));
            geo.body_width_mm = max(800, min(2200, geo.body_width_mm));
        end

        function v = readScalar(s, name)
            v = nan;
            if ~isfield(s, name)
                return;
            end
            raw = s.(name);
            if isnumeric(raw)
                v = double(raw);
            elseif isstring(raw) || ischar(raw)
                v = str2double(string(raw));
            elseif iscell(raw)
                v = str2double(string(raw{1}));
            end
        end

        function [V, F] = boxMesh(origin, dims)
            % Прямоугольный параллелепипед: origin — мин. угол, dims — [L W H].
            ox = origin(1);
            oy = origin(2);
            oz = origin(3);
            L = dims(1);
            W = dims(2);
            H = dims(3);
            V = [
                ox,      oy,      oz;
                ox + L,  oy,      oz;
                ox + L,  oy + W,  oz;
                ox,      oy + W,  oz;
                ox,      oy,      oz + H;
                ox + L,  oy,      oz + H;
                ox + L,  oy + W,  oz + H;
                ox,      oy + W,  oz + H];
            F = [
                1 2 3 4;
                5 6 7 8;
                1 2 6 5;
                2 3 7 6;
                3 4 8 7;
                4 1 5 8;
                1 4 8 5;
                2 1 5 6];
        end

        function Ftri = triangulateFaces(Fquad)
            n = size(Fquad, 1);
            Ftri = zeros(2 * n, 3);
            for i = 1:n
                q = Fquad(i, :);
                if numel(q) == 3
                    Ftri(2 * i - 1, :) = q;
                    Ftri(2 * i, :) = q;
                else
                    Ftri(2 * i - 1, :) = q([1 2 3]);
                    Ftri(2 * i, :) = q([1 3 4]);
                end
            end
        end

        function b = computeBounds(model)
            V = zeros(0, 3);
            names = fieldnames(model.parts);
            for i = 1:numel(names)
                V = [V; model.parts.(names{i}).V]; %#ok<AGROW>
            end
            if isempty(V)
                b = [0 1 0 1 0 1];
                return;
            end
            b = [min(V(:, 1)), max(V(:, 1)), ...
                 min(V(:, 2)), max(V(:, 2)), ...
                 min(V(:, 3)), max(V(:, 3))];
        end
    end
end