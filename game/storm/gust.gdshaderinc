// The same fronts cross the orchard, the apron and the county cameras.
// Place is local XZ. The west side meets the squall a little earlier.
float squall(float now, vec2 place) {
    float t = now-.086*place.x-.049*place.y;
    float bank = .71*sin(.201*t-.78)+.42*sin(.431*t+.837);
    float breath = .513*sin(.767*t+.39)+.187*sin(1.271*t-.55);
    return smoothstep(-.83,1.19,bank+breath);
}

// Positive velocity throughout. Modulating elapsed TIME directly by a
// changing rain value used to jump several metres late in a long shift.
float runoff_phase(float now) {
    return .813*now+.28*sin(.431*now+.029)+.094*sin(1.271*now-.187);
}
