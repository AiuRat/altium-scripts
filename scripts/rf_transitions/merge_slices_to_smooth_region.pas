{==============================================================================}
{ Скрипт: MergeSlicesToSmoothRegion.pas                                        }
{ Назначение: Слияние ступеней в гладкий конусный переход (Solid Region)      }
{             с полным сглаживанием ступенек и сохранением размеров 1:1.       }
{==============================================================================}

Function MinVal(A, B : Integer) : Integer;
Begin
    If A < B Then Result := A Else Result := B;
End;

Function MaxVal(A, B : Integer) : Integer;
Begin
    If A > B Then Result := A Else Result := B;
End;

Procedure MergeSelectedSlicesToSmoothRegion;
Var
    Board       : IPCB_Board;
    Iterator    : IPCB_BoardIterator;
    Prim        : IPCB_Primitive;
    Fill        : IPCB_Fill;
    Track       : IPCB_Track;
    NewRegion   : IPCB_Region;
    Contour     : IPCB_Contour;
    TargetLayer : Integer;
    TargetNet   : IPCB_Net;
    
    Slice_X1    : Array[0..500] Of Integer;
    Slice_X2    : Array[0..500] Of Integer;
    Slice_Y1    : Array[0..500] Of Integer;
    Slice_Y2    : Array[0..500] Of Integer;
    Slice_Obj   : Array[0..500] Of IPCB_Primitive;
    Count       : Integer;
    
    i, j        : Integer;
    TempC       : Integer;
    TempObj     : IPCB_Primitive;
    CurrentY1   : Integer;
    CurrentY2   : Integer;
Begin
    Board := PCBServer.GetCurrentPCBBoard;
    If Board = Nil Then
    Begin
        ShowMessage('Ошибка: Откройте файл платы (*.PcbDoc)!');
        Exit;
    End;

    Count := 0;
    TargetLayer := 1;
    TargetNet := Nil;

    // 1. Собираем все выделенные кусочки
    Iterator := Board.BoardIterator_Create;
    Iterator.AddFilter_ObjectSet(MkSet(eFillObject, eTrackObject));
    Iterator.AddFilter_LayerSet(AllLayers);

    Prim := Iterator.FirstPCBObject;
    While Prim <> Nil Do
    Begin
        If Prim.Selected Then
        Begin
            TargetLayer := Prim.Layer;
            If Prim.Net <> Nil Then TargetNet := Prim.Net;

            If Prim.ObjectId = eFillObject Then
            Begin
                Fill := Prim;
                Slice_X1[Count] := MinVal(Fill.X1Location, Fill.X2Location);
                Slice_X2[Count] := MaxVal(Fill.X1Location, Fill.X2Location);
                Slice_Y1[Count] := MinVal(Fill.Y1Location, Fill.Y2Location);
                Slice_Y2[Count] := MaxVal(Fill.Y1Location, Fill.Y2Location);
                Slice_Obj[Count] := Prim;
                Inc(Count);
            End
            Else If Prim.ObjectId = eTrackObject Then
            Begin
                Track := Prim;
                Slice_X1[Count] := MinVal(Track.X1, Track.X2);
                Slice_X2[Count] := MaxVal(Track.X1, Track.X2);
                Slice_Y1[Count] := MinVal(Track.Y1, Track.Y2) - (Track.Width Div 2);
                Slice_Y2[Count] := MaxVal(Track.Y1, Track.Y2) + (Track.Width Div 2);
                Slice_Obj[Count] := Prim;
                Inc(Count);
            End;
        End;
        Prim := Iterator.NextPCBObject;
    End;
    Board.BoardIterator_Destroy(Iterator);

    If Count < 2 Then
    Begin
        ShowMessage('Выделите исходные кусочки (если вы уже объединили их — нажмите Ctrl+Z, чтобы вернуть кусочки, выделите и запустите снова).');
        Exit;
    End;

    // 2. Сортируем кусочки слева направо по оси X
    For i := 0 To Count - 2 Do
    Begin
        For j := i + 1 To Count - 1 Do
        Begin
            If Slice_X1[j] < Slice_X1[i] Then
            Begin
                TempC := Slice_X1[i]; Slice_X1[i] := Slice_X1[j]; Slice_X1[j] := TempC;
                TempC := Slice_X2[i]; Slice_X2[i] := Slice_X2[j]; Slice_X2[j] := TempC;
                TempC := Slice_Y1[i]; Slice_Y1[i] := Slice_Y1[j]; Slice_Y1[j] := TempC;
                TempC := Slice_Y2[i]; Slice_Y2[i] := Slice_Y2[j]; Slice_Y2[j] := TempC;
                TempObj := Slice_Obj[i]; Slice_Obj[i] := Slice_Obj[j]; Slice_Obj[j] := TempObj;
            End;
        End;
    End;

    // 3. Построение сглаженного контура без ступенек
    Contour := PCBServer.PCBContourFactory;

    // Левый торец (начало)
    Contour.AddPoint(Slice_X1[0], Slice_Y1[0]);
    Contour.AddPoint(Slice_X1[0], Slice_Y2[0]);

    // Верхняя кромка: плавный наклонный переход по длине каждой ступеньки
    CurrentY2 := Slice_Y2[0];
    For i := 0 To Count - 1 Do
    Begin
        If (i > 0) And (Slice_Y2[i] <> Slice_Y2[i-1]) Then
        Begin
            // Плавная диагональ вместо вертикальной ступеньки
            Contour.AddPoint(Slice_X2[i], Slice_Y2[i]);
            CurrentY2 := Slice_Y2[i];
        End
        Else
        Begin
            // Прямой горизонтальный участок (вход/выход)
            Contour.AddPoint(Slice_X2[i], CurrentY2);
        End;
    End;

    // Правый торец (конец)
    Contour.AddPoint(Slice_X2[Count - 1], Slice_Y1[Count - 1]);

    // Нижняя кромка: плавный наклонный переход справа налево
    CurrentY1 := Slice_Y1[Count - 1];
    For i := Count - 1 Downto 0 Do
    Begin
        If (i > 0) And (Slice_Y1[i-1] <> Slice_Y1[i]) Then
        Begin
            // Плавная диагональ вместо вертикальной ступеньки
            Contour.AddPoint(Slice_X1[i], Slice_Y1[i-1]);
            CurrentY1 := Slice_Y1[i-1];
        End
        Else
        Begin
            // Прямой горизонтальный участок
            Contour.AddPoint(Slice_X1[i], CurrentY1);
        End;
    End;

    // 4. Создаем монолитный сглаженный Region
    PCBServer.PreProcess;
    Try
        NewRegion := PCBServer.PCBObjectFactory(eRegionObject, 1, 1);
        NewRegion.SetOutlineContour(Contour);
        NewRegion.Layer := TargetLayer;
        If TargetNet <> Nil Then NewRegion.Net := TargetNet;

        Board.AddPCBObject(NewRegion);

        // Удаляем старые кусочки
        For i := 0 To Count - 1 Do
        Begin
            Board.RemovePCBObject(Slice_Obj[i]);
        End;

        NewRegion.Selected := True;
    Finally
        PCBServer.PostProcess;
    End;

    // Обновляем экран
    Client.SendMessage('PCB:Zoom', 'Action=Redraw', 255, Client.CurrentView);
End;