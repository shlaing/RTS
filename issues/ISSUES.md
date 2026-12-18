## Issues 

+ (Resolved) ASWD movements wrongly when the orientation changes by Q or E 
    - WASD panning goes the wrong way after rotating the camera with Q or E. Make panning relative to the camera's current yaw: W is screen up, S down, A left and D right at all four rotations. Flatten the direction onto the ground so panning doesn't change camera height, and normalise it so diagonal panning isn't faster. Change only the view, not the sim. Write a failing test for all four rotations first, then fix it and tell me the cause.

- Add Bubble at the top of the soldier for their state+status (in future , replace with speech/talks etc.)