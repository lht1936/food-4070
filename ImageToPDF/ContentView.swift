import SwiftUI
import UniformTypeIdentifiers
import PDFKit

struct ContentView: View {
    @StateObject private var viewModel = ImageToPDFViewModel()
    @State private var isExporting = false
    @State private var exportURL: URL?
    
    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具栏
            HStack {
                Button(action: {
                    viewModel.selectImages()
                }) {
                    HStack {
                        Image(systemName: "plus")
                        Text("添加图片")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                
                Button(action: {
                    viewModel.clearImages()
                }) {
                    HStack {
                        Image(systemName: "trash")
                        Text("清空所有")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.images.isEmpty)
                
                Spacer()
                
                Button(action: {
                    generateAndExportPDF()
                }) {
                    HStack {
                        Image(systemName: "square.and.arrow.down")
                        Text("导出PDF")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.images.isEmpty)
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))
            
            Divider()
            
            // 主内容区
            if viewModel.images.isEmpty {
                emptyStateView
            } else {
                imageGridView
            }
        }
        .fileImporter(
            isPresented: $viewModel.isShowingImagePicker,
            allowedContentTypes: [.image],
            allowsMultipleSelection: true
        ) { result in
            viewModel.handleImageSelection(result: result)
        }
        .fileExporter(
            isPresented: $isExporting,
            document: viewModel.pdfDocument,
            contentType: .pdf,
            defaultFilename: "CombinedImages.pdf"
        ) { result in
            switch result {
            case .success(let url):
                print("PDF saved to: \(url)")
            case .failure(let error):
                print("Error saving PDF: \(error)")
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 80))
                .foregroundColor(.secondary)
            
            Text("还没有添加图片")
                .font(.title)
                .fontWeight(.medium)
            
            Text("点击上方的\"添加图片\"按钮，或拖拽图片到此处")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button(action: {
                viewModel.selectImages()
            }) {
                Text("开始添加图片")
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDrop(of: [.fileURL], delegate: viewModel)
    }
    
    private var imageGridView: some View {
        ScrollView {
            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 200, maximum: 300), spacing: 16)
            ], spacing: 16) {
                ForEach(viewModel.images.indices, id: \.self) { index in
                    ImageItemView(
                        imageItem: viewModel.images[index],
                        index: index,
                        onMoveUp: { viewModel.moveImageUp(at: index) },
                        onMoveDown: { viewModel.moveImageDown(at: index) },
                        onDelete: { viewModel.removeImage(at: index) }
                    )
                }
            }
            .padding()
        }
    }
    
    private func generateAndExportPDF() {
        if viewModel.generatePDF() {
            isExporting = true
        }
    }
}

struct ImageItemView: View {
    let imageItem: ImageItem
    let index: Int
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 图片缩略图
            ZStack(alignment: .topTrailing) {
                Image(nsImage: imageItem.image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 180)
                    .clipped()
                    .cornerRadius(8)
                
                Text("\(index + 1)")
                    .font(.caption)
                    .fontWeight(.bold)
                    .padding(6)
                    .background(Circle().fill(Color.accentColor))
                    .foregroundColor(.white)
                    .padding(8)
            }
            
            // 底部控制栏
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(imageItem.fileName)
                        .font(.caption)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    
                    Text(imageItem.formattedSize)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                HStack(spacing: 4) {
                    Button(action: onMoveUp) {
                        Image(systemName: "chevron.up")
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.borderless)
                    
                    Button(action: onMoveDown) {
                        Image(systemName: "chevron.down")
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.borderless)
                    
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .foregroundColor(.red)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, 4)
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
}

class ImageToPDFViewModel: ObservableObject {
    @Published var images: [ImageItem] = []
    @Published var isShowingImagePicker = false
    @Published var pdfDocument: PDFDocumentFile?
    
    func selectImages() {
        isShowingImagePicker = true
    }
    
    func handleImageSelection(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            for url in urls {
                if let image = NSImage(contentsOf: url),
                   let fileSize = getFileSize(at: url) {
                    let imageItem = ImageItem(
                        image: image,
                        url: url,
                        fileName: url.lastPathComponent,
                        fileSize: fileSize
                    )
                    images.append(imageItem)
                }
            }
        case .failure(let error):
            print("Error selecting images: \(error)")
        }
    }
    
    func clearImages() {
        images.removeAll()
    }
    
    func removeImage(at index: Int) {
        guard images.indices.contains(index) else { return }
        images.remove(at: index)
    }
    
    func moveImageUp(at index: Int) {
        guard index > 0 else { return }
        images.swapAt(index, index - 1)
    }
    
    func moveImageDown(at index: Int) {
        guard index < images.count - 1 else { return }
        images.swapAt(index, index + 1)
    }
    
    func generatePDF() -> Bool {
        guard !images.isEmpty else { return false }
        
        let pageSize = CGSize(width: 612, height: 792)
        
        let tempDir = NSTemporaryDirectory()
        let tempPDFPath = (tempDir as NSString).appendingPathComponent("temp_\(UUID().uuidString).pdf")
        let tempPDFURL = URL(fileURLWithPath: tempPDFPath)
        
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        let emptyDict = [:] as CFDictionary
        
        guard let consumer = CGDataConsumer(url: tempPDFURL as CFURL) else {
            return false
        }
        
        guard let pdfContext = CGContext(
            consumer: consumer,
            mediaBox: &mediaBox,
            emptyDict
        ) else {
            return false
        }
        
        for imageItem in images {
            autoreleasepool {
                let image = imageItem.image
                
                let imageRect = calculateImageRect(
                    imageSize: image.size,
                    pageSize: NSSize(width: pageSize.width, height: pageSize.height),
                    padding: 40
                )
                
                pdfContext.beginPDFPage(emptyDict)
                
                pdfContext.setFillColor(gray: 1.0, alpha: 1.0)
                pdfContext.fill(mediaBox)
                
                if let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                    pdfContext.saveGState()
                    pdfContext.translateBy(x: imageRect.minX, y: imageRect.maxY)
                    pdfContext.scaleBy(x: 1, y: -1)
                    let drawRect = CGRect(origin: .zero, size: imageRect.size)
                    pdfContext.draw(cgImage, in: drawRect)
                    pdfContext.restoreGState()
                }
                
                pdfContext.endPDFPage()
            }
        }
        
        pdfContext.closePDF()
        
        do {
            let data = try Data(contentsOf: tempPDFURL)
            pdfDocument = PDFDocumentFile(data: data)
            try FileManager.default.removeItem(at: tempPDFURL)
            return true
        } catch {
            print("Error reading PDF data: \(error)")
            return false
        }
    }
    
    private func calculateImageRect(
        imageSize: NSSize,
        pageSize: NSSize,
        padding: CGFloat
    ) -> CGRect {
        let availableWidth = pageSize.width - (padding * 2)
        let availableHeight = pageSize.height - (padding * 2)
        
        let widthRatio = availableWidth / imageSize.width
        let heightRatio = availableHeight / imageSize.height
        
        let scale = min(widthRatio, heightRatio)
        
        let scaledWidth = imageSize.width * scale
        let scaledHeight = imageSize.height * scale
        
        let x = (pageSize.width - scaledWidth) / 2
        let y = (pageSize.height - scaledHeight) / 2
        
        return CGRect(x: x, y: y, width: scaledWidth, height: scaledHeight)
    }
    
    private func getFileSize(at url: URL) -> UInt64? {
        do {
            let attributes = try url.resourceValues(forKeys: [.fileSizeKey])
            return attributes.fileSize.map { UInt64($0) }
        } catch {
            print("Error getting file size: \(error)")
            return nil
        }
    }
}

extension ImageToPDFViewModel: DropDelegate {
    func performDrop(info: DropInfo) -> Bool {
        guard info.hasItemsConforming(to: [.fileURL]) else { return false }
        
        let group = DispatchGroup()
        var droppedImages: [ImageItem] = []
        
        for item in info.itemProviders(for: [.fileURL]) {
            group.enter()
            item.loadObject(ofClass: URL.self) { [weak self] url, error in
                defer { group.leave() }
                
                guard let self = self,
                      let url = url as? URL,
                      let image = NSImage(contentsOf: url),
                      let fileSize = self.getFileSize(at: url) else { return }
                
                let imageItem = ImageItem(
                    image: image,
                    url: url,
                    fileName: url.lastPathComponent,
                    fileSize: fileSize
                )
                
                droppedImages.append(imageItem)
            }
        }
        
        group.notify(queue: .main) { [weak self] in
            self?.images.append(contentsOf: droppedImages)
        }
        
        return true
    }
    
    func dropEntered(info: DropInfo) {
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .copy)
    }
    
    func dropExited(info: DropInfo) {
    }
}

struct ImageItem: Identifiable {
    let id = UUID()
    let image: NSImage
    let url: URL
    let fileName: String
    let fileSize: UInt64
    
    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(fileSize), countStyle: .file)
    }
}

struct PDFDocumentFile: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf] }
    
    let data: Data
    
    init(data: Data) {
        self.data = data
    }
    
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper(regularFileWithContents: data)
    }
}
